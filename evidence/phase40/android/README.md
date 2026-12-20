# Android 7 覆盖安装与行会商路实测

本轮以已关机的 3.2 专用 Sorrel 模拟器为源，完整复制磁盘到 `tmp/mobile40/avd`。测试使用 Android 7.0、API 24、x86_64、单核 TCG、SwiftShader 和 768 × 432 横屏。仅操作副本，走正式游戏界面，未清数据、切换旅程或编辑存档。

## 发布包与旧档

|安装阶段|版本|版本码|APK 字节数|SHA-256|
|---|---|---|---:|---|
|[升级前](baseline/actions.txt)|0.3.2|10|95,147,271|`8b3afee5d2ae5529bb91999b533b75d5ef8471cf0ac2125b10c98fe700e3a9f5`|
|[升级后](release/actions.txt)|0.4.0|11|95,233,823|`abd5884198f070ac87738982416ff22b7fcfd579d2c70126c21a7e15ab00c8fa`|

应用包名为 `org.mountaintraveler.snowgarden.phase2`。先核对 3.2 的设备端 `base.apk` 与发布包，再用 `aapt` 检查 4.0 清单、比对预期哈希，执行 `pm install -r`，回读设备端新包。两版回读哈希各自与发布包一致。系统记录的首次安装时间均为 2026-12-20 03:22:55。

[升级前](baseline/02-pause.png)与[升级后](release/02-pause.png)的暂停页均显示旅程二、灯河镇、1 分 54 秒、存档 85、下一步「风轮火札」、本地规则。开机后 3.2 曾先以竖屏进入游戏再旋转，横屏暂停页背后的地图与 4.0 不同。文字区按亮度阈值 130 比较，掩码相差 1 个像素。

## 实测过程

1. [继续旅途](guild/03-resume.png)回到灯河公会，石遥仍同行。点[冒险者公会](guild/04-guild.png)进入[行会商路](guild/05-ledger.png)，有矿石、铜活字、术书和行粮四单。先看[商号行情](market/06-market.png)、[往来账](market/07-book.png)、[石遥生涯](market/08-career.png)。
2. 在[行会名录](market/09-group.png)创建[旅人团](market/10-found.png)，目标为通商备粮。[邀请石遥](order/11-invite.png)后，他成为本会成员，仍然同行。
3. 选[运单 002](order/13-type.png)，将两件铜活字从灯河铁铺送至铃禾书坊。货款 8 灯铢，运费 2 灯铢。游戏时间 01:54 [承接并追踪](order/14-take.png)，沿北岸向东，转向南[过桥](route/16-bridge.png)走到[铁铺](route/17-smith.png)。02:05 点[装运铜活字](route/18-pickup.png)，[运单](route/19-carry.png)变为「我的 · 送货中」。[账簿](route/20-escrow.png)显示托管 10 灯铢、商号余款 134 灯铢。
4. 沿南岸向东，再从[东桥](route/22-east.png)向北到[书坊](route/23-shop.png)。02:15 [交货](delivery/24-deliver.png)，[流水](delivery/27-receipt.png)显示书坊付货款 8、运费 2，托管归零。[运费结算](delivery/28-paid.png)和[行会纪事](delivery/29-club-log.png)显示旅人和旅人团各得 1 灯铢。旅人持款从 3 增至 4，[行会](delivery/31-group.png)完成 1 单、团费 1 灯铢。

|画面数据|[承接前](market/06-market.png)|[交货后](delivery/30-market.png)|[冷启动后](return/41-market.png)|
|---|---:|---:|---:|
|灯河铁铺余款（灯铢）|48|56|56|
|铃禾书坊余款（灯铢）|48|38|38|
|书坊可用铜活字（件）|0|2|2|
|书坊铜活字运单价（灯铢／件）|4|3|3|

## 冷启动

从[暂停页](delivery/33-pause.png)强制停止应用，确认原进程结束，再[冷启动](return/34-pause.png)。两次均显示灯河镇、存档 102、下一步「回折枝驿寻山泉」。**强停前显示 2 分 16 秒，恢复时显示 2 分 15 秒，相差 1 秒。** 交货发生在 2 分 15 秒，重启后[商路流水](return/38-receipt.png)、[唯一一笔运费结算](return/39-paid.png)和[行会纪事](return/40-club-log.png)仍在，[运单列表](return/37-orders.png)剩其余三单。[旅人团](return/42-group.png)保留 2 名成员、已完成 1 单、团费 1 灯铢。[石遥的生涯](return/43-career.png)记得受邀入会，[人物详情](return/44-shi.png)显示石遥仍同行，掌握地脉与火球，对旅人的好感为 +2。

[应用诊断](return/actions.txt)在日志中识别出游戏进程 2216、3039 和 3344。未检测到游戏崩溃、游戏无响应或 Godot 引擎错误标记。本轮未验证运输途中强停、撤单、退会或分红。


## 验证范围

[端口与启动记录](ports.txt)列出 ADB 5073、模拟器 5602 和 5603 的回环监听。来宾网络模式为 `restrict=on`，DNS 设置为 `127.0.0.1`，游戏使用本地规则。宿主工具提示忽略不可用的本地代理。已建立的 TCP 连接只做抽样检查，未审计宿主机全部流量。未在实体机、ARM 设备或在线模型环境复测。

[截图摘要](comparison.txt)记录所选 PNG 的 SHA-256、暂停界面的差异及存档文字范围的亮像素比较。动作日志记录截屏时间、文件名和哈希，含启动过渡帧。证据目录仅保留目视核对的游戏画面、测试脚本、操作记录和诊断摘要，不含模拟器磁盘、游戏私有文件或完整系统日志。

## 如何复测

本次使用独立测试目录 `tmp/mobile40`、已关机的 3.2 专用 AVD `tmp/mobile32/avd`、本地工具 `tmp/android` 下的 SDK 与模拟器、`dist` 中的两版 APK 及装有 Pillow 和 NumPy 的 Python 3.11 或更高版本。把本目录中的脚本、`target.sha256` 和清单复制到独立工作区里空的 `tmp/mobile40`。使用相同测试存档，按以下次序分段执行并逐屏核对。虚拟摇杆的参数依次为横向位移、纵向位移、按住的毫秒数和截屏名。模拟速度会影响步数和世界时间，请按画面调整。

```powershell
.\clone.ps1
.\boot.ps1
.\ports.ps1
python -B run.py baseline boot verify launch wait:7 shot:02-pause
python -B check.py baseline
python -B run.py baseline shot:03-settled stop
python -B run.py release install verify launch wait:6 shot:02-pause
python -B paths.py guild '542,349,03-resume' '685,86,04-guild' '355,65,05-ledger'
python -B paths.py market '275,53,06-market' '620,376,07-book' '528,53,08-career' '444,53,09-group' '192,358,10-found'
python -B paths.py order '660,180,11-invite' '190,53,12-list' '185,187,13-type' '593,362,14-take' 'walk=60,0,2950,15-east'
python -B paths.py route 'walk=60,0,7600,16-bridge'
python -B paths.py route 'walk=0,58,6630,17-smith'
python -B paths.py route '510,382,18-pickup' '157,144,19-carry' '359,53,20-escrow'
python -B paths.py route '698,53,21-return' 'walk=59,0,10950,22-east'
python -B paths.py route 'walk=4,-60,9230,23-shop'
python -B paths.py delivery '510,382,24-deliver' '685,86,25-board' '355,65,26-orders' '359,53,27-receipt' '430,108,28-paid'
python -B paths.py delivery '552,108,29-club-log' '275,53,30-market' '444,53,31-group' '698,53,32-road' '720,35,33-pause'
python -B run.py return stop launch wait:4 shot:34-pause
python -B paths.py return '542,349,35-resume' '685,86,36-guild' '355,65,37-orders' '359,53,38-receipt' '430,108,39-paid'
python -B paths.py return '552,108,40-club-log' '275,53,41-market' '444,53,42-group' '528,53,43-career' '395,360,44-shi'
.\ports.ps1
python -B check.py return
python -B run.py return stop shutdown
.\ports.ps1 -Closed
```

按实际情况更新 `shots.txt` 和 `pairs.txt` 清单，并将报告放入复测目录，执行 `python -B collect.py` 核对证据。
