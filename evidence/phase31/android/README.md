# Android 7 模拟器验收

测试仅在完整复制的 Sorrel AVD 中进行。环境为 Android 7.0 API 24、x86_64、单核 TCG、SwiftShader，横屏 768 × 432。模拟器端口 5598、5599 和 ADB 服务端口 5069 均仅监听环回地址。网络采用 restrict=on 与本地 DNS，游戏使用本地规则。

## 覆盖安装与旧档

沿用应用标识 `org.mountaintraveler.snowgarden.phase2`，使用 `pm install -r` 保留数据。Android 报告两次首次安装时间均为 2026-12-20 03:22:55。两个版本的安装文件和设备回读的 base.apk 分别具有相同的 SHA-256。

|操作日志|版本|版本码|SHA-256|
|---|---|---|---|
|[baseline](baseline/actions.txt)|0.3.0|8|ddc145ac2a2bcd00df494e17f8bfcd4ddad6892d8feb2e655026144e1ac9b336|
|[release](release/actions.txt)|0.3.1|9|56f09dd415bb280e3fb403875263811c9284758c9d719488b5e27aca88b00b4e|

[旧版冷启](baseline/02-pause.png)与[新版首次启动](release/02-pause.png)的 PNG 字节完全一致。两者均为旅程二、灯河镇、0 分 53 秒、存档 40，下一步为灯河公会。继续后[石遥仍在公会前同行](release/03-guild.png)。

## 触摸操作

1. 点击左侧「术典」，依次浏览火球、冰锥、连雷、风刃和地脉，再浏览六件装备及武器、防具、饰品三个位置。见 release 中的 04—14。切回「五系法术」时页面选中已学的火球，点追踪后显示[风轮火札，42 步](release/16-pin.png)。
2. 在公会前点石遥头像进入[人物页](interaction/18-shi.png)，再点「互学法术」。旅人[向石遥学会地脉](interaction/20-learn.png)，又[教会石遥火球](interaction/22-teach.png)。对旅人的好感从 +0 变成 [+2](interaction/27-trust.png)，旅人的灯铢仍为 3。
3. 在[术典](interaction/23-book.png)点主位，地脉由次位调至主位，火球移至次位。[术典](interaction/25-slot.png)和[战斗按键](interaction/26-field.png)均显示新的顺序。
4. 两个 Android 触摸槽分别操作摇杆和闪避。按住摇杆向右移动时，第二指点闪避，精力由 [100](route/29-dash-stick.png) 降至 [84](route/29-dash-both.png)，目标距离由 42 步缩短到 41 步。抬指后两帧的背景位移为 0 像素。位移来自画面相关性估算，按住期间同时有普通行走和闪避。
5. [暂停](route/30-pause.png)后强制停止应用，再[冷启动](return/34-pause.png)。两次均是旅程二、灯河镇、存档 46、下一步风轮火札。计时由 0 分 58 秒变为 0 分 57 秒，相差 1 秒。继续后[地脉主位、火球次位](return/37-quake.png)保持，[石遥同行、掌握两术、好感 +2](return/39-shi.png)保持。再次互学时双方均无可重复学习的法术，见 return 中的 40 和 41。

## 范围与证据

check.py 在[筛选后的日志](return/actions.txt)中识别到游戏进程 2309、2569 和 3011，未发现游戏崩溃、ANR 或 Godot 错误标记。

本轮未使用真实模型或公网网关。未测实体手机、ARM 性能、中文输入法、书页的现场研读、战斗施法命中、付费拜师或实际购入装备。

各子目录的 actions.txt 记录时间、按键、触摸槽和截图摘要。[comparison.txt](comparison.txt) 包含暂停画面对比、位移估算及 39 张经检查的原始横屏截图摘要。仅整理游戏画面、脚本、操作及诊断摘要，未包含模拟器磁盘、游戏私有文件或完整系统日志。

脚本记录本次操作。复测需要另备本地 SDK、旧版专用测试 AVD、上述两版 APK 和 Python 依赖，在独立的 tmp/mobile31 目录运行。clone.ps1 复制上次的测试镜像，boot.ps1 受限启动。run.py 执行版本核对、覆盖安装与冷启，paths.py 和 walk.py 经由 touch_console.py 发送触摸输入。collect.py 根据 shots.txt 及 pairs.txt 整理图片、操作记录及比较结果。
