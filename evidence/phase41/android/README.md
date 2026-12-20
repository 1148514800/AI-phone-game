# Android 7 覆盖安装与旅程二实测

本轮使用已关机的 4.0 专用模拟器 Sorrel，在 `tmp/mobile41/avd` 完整复制其磁盘。副本使用 Android 7.0、API 24、x86_64、单核 TCG、SwiftShader 和 768 × 432 横屏。通过游戏界面操作，未清数据、切换旅程或改写存档文件。

## 发布包与旧档

|安装阶段|版本|版本码|APK 字节数|SHA-256|
|---|---|---|---:|---|
|[升级前](baseline/actions.txt)|0.4.0|11|95,233,823|`abd5884198f070ac87738982416ff22b7fcfd579d2c70126c21a7e15ab00c8fa`|
|[升级后](release/actions.txt)|0.4.1|12|95,300,140|`47320187a3b79e28e8c0ff4f648296fc648991aa34e6d60d24e9980eff97e25d`|

包名为 `org.mountaintraveler.snowgarden.phase2`。两份 APK 都通过了 `apksigner verify` 的 v2 验证，均为单签名，签名证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。

首次启动 4.0 时，模拟器弹出“Process system isn't responding”。选择等待后恢复，连续两张截屏相同。[旧版暂停页](baseline/04-settled.png)显示旅程二、灯河镇、2 分 15 秒、存档 102、下一步「回折枝驿寻山泉」、本地规则。旧版应用日志没有识别出游戏本身的无响应、崩溃或引擎错误标记。

执行 `pm install -r` 覆盖安装。系统首次安装时间仍为 2026-12-20 03:22:55，两版回读到的 `base.apk` 摘要均与对应发布文件一致。[新版暂停页](release/05-pause.png)显示的旅程、时间、存档、目标和规则与升级前一致。旧版开机后曾竖屏转横屏，暂停框后的地图有差异。

## 旧商路与新追踪

1. [继续旅途](guild/06-resume.png)回到铃禾书坊的术师铃禾身边，石遥仍在同行。「传闻」位于「术典」右侧。点[冒险者公会](guild/07-guild.png)进入[行会商路](guild/08-ledger.png)，未承接的矿石、术书、行粮三单仍在，旅人持款 4 灯铢。
2. [旅人团](guild/09-group.png)仍以通商备粮为目标，会长旅人，成员石遥，完成 1 单，团费 1 灯铢。[石遥的生涯](guild/10-career.png)记得受邀入会，心念是「探明安全的采药路，给驿站带药」。[商号行情](guild/11-market.png)显示铁铺余款 56、书坊余款 38 灯铢，书坊可用铜活字 2 件。[旧流水](guild/12-ledger.png)保留了 02:15 的 002 号交货记录，[运费结算](guild/13-paid.png)仅此一笔，旅人、旅人团各获 1 灯铢。
3. 打开[月弦遗歌](rumors/15-rumors.png)，进度为 0 / 4，四个去向均可见。点「去归灯台」，[顶部目标](map/16-pin.png)切换为「传闻 / 灯河镇，归灯台 72 步」。[全图](map/19-settled.png)和[沿途放大](map/20-map.png)均画出从书坊附近向西过河的路线，按路径约 75 步。模拟器首次打开行旅图有绘制延迟，等画面稳定后再读图。
4. 回到商路，选[003 号运单](order/24-books.png)，从铃禾书坊送两本术书到折枝驿。货款 10、运费 4 灯铢，取货限 150 秒，送货限 240 秒。[承接后](order/25-take.png)左侧出现「运单」，「传闻」移至下一行。点[装运术书](order/26-load.png)，[运单](order/27-carry.png)显示送货中。[流水](order/28-escrow.png)记录 02:17 装货，托管 14 灯铢，商号余款共 128 灯铢。
5. 从运单下方再次打开[传闻](order/30-rumors.png)，[重新追踪归灯台](order/31-pin.png)，「运单」仍可见。向西拖动虚拟摇杆，[距归灯台从 72 步减至 64 步](route/32-west.png)，石遥跟了过来。

## 切后台与强停

通过 Android Home 键切至后台，再将原任务带回前台。两次前台和中间后台的[进程号](focus/actions.txt)均为 2810。回到[暂停页](focus/33-pause.png)，界面显示旅程二、灯河镇、2 分 24 秒、存档 111、下一步「归灯台」。

执行 `am force-stop`，确认原进程退出，再启动得到新进程号 3167。[冷启动暂停页](return/34-pause.png)与强停前截图逐字节相同。[继续旅途](return/35-west.png)后仍距归灯台 64 步，石遥同行。[运单 003](return/36-carry.png)仍在送货中，限时还剩 233 秒。装货后游戏时间经过 7 秒，倒计时没有重置为 240 秒。[账簿](return/37-book.png)仍有托管款 14 灯铢、商号余款 128 灯铢，003 号仅承运和提货各一条。[旅人团](return/38-group.png)仍有两名成员、1 单、团费 1 灯铢。

[应用诊断](return/actions.txt)识别了 2290、2810、3167 三次引擎初始化。未检出引擎错误、游戏无响应或游戏崩溃标记。本次在 4.1 中承运并验证运输途中的恢复，未跑完 003 号交货、超时退单、遗物解谜或试验 4.0 尚在运输中的存档。

## 验证范围

[端口与启动记录](ports.txt)列出 ADB 5075、模拟器 5604 和 5605 的回环监听。来宾网络使用 `restrict=on`，DNS 指向 `127.0.0.1`。启动时宿主工具提示忽略不可用的本地代理，已建立的 TCP 连接只做抽样检查。未审计宿主全部流量，未在实体机、ARM 或在线模型环境测试。

[截图摘要](comparison.txt)记录所选 PNG 的 SHA-256、暂停页差异及存档文字区域的亮像素差异。动作日志包含过渡帧的时间与摘要。证据目录仅保留目视检查的游戏画面、脚本和脱敏记录，不含模拟器磁盘、游戏私有文件或完整系统日志。

## 复测

在同一目录结构的独立工作区内，准备好已关机的 4.0 测试副本 `tmp/mobile40/avd`、同目录中的模拟器检查时间文件、本地 `tmp/android` 工具链、两个发布 APK 和装有 Pillow、NumPy 的 Python 3.11 或更高版本。复制本目录顶层的脚本、说明、`target.sha256`、`shots.txt` 与 `pairs.txt` 到空的 `tmp/mobile41`。以下命令在该目录内执行。按画面分段确认，摇杆参数依次为横向位移、纵向位移、按住的毫秒数和截图名。模拟速度会影响步数、计时和其他旅人的活动。

```powershell
.\clone.ps1
.\boot.ps1
.\ports.ps1
python -B run.py baseline boot verify launch wait:7 shot:02-pause
python -B check.py baseline
# 本次仅在 4.0 首次横屏的系统弹窗内选择等待。复测时如有相同弹窗，改用下一行注释中的命令。
# python -B paths.py baseline '267,294,03-wait' 'wait=3' 'shot=04-settled'
python -B run.py baseline shot:04-settled
python -B run.py baseline stop
python -B run.py release install verify launch wait:6 shot:05-pause
python -B paths.py guild '542,349,06-resume' '685,86,07-guild' '355,65,08-ledger' '444,53,09-group'
python -B paths.py guild '528,53,10-career' '275,53,11-market' '359,53,12-ledger' '430,108,13-paid'
python -B paths.py rumors '698,54,14-hud' '151,144,15-rumors'
python -B paths.py map '223,286,16-pin' '625,33,17-map' '365,378,18-world'
# 首次打开地图时，等全图稳定后再拍。
python -B paths.py map 'shot=19-settled'
python -B paths.py map '365,378,20-map' '649,385,21-world' '685,86,22-guild' '355,65,23-orders'
python -B paths.py order '185,187,24-books' '593,362,25-take' '510,382,26-load' '155,144,27-carry'
python -B paths.py order '359,52,28-escrow' '697,53,29-loaded' '154,193,30-rumors' '223,286,31-pin'
python -B paths.py route 'walk=-60,0,11800,32-west'
python -B run.py focus focus shot:33-pause
python -B run.py return stop launch wait:5 shot:34-pause
python -B paths.py return '542,349,35-west' '155,144,36-carry' '359,52,37-book' '444,53,38-group'
python -B check.py return
.\ports.ps1
python -B run.py return stop shutdown
.\ports.ps1 -Closed
```

按实际画面复查、更新报告和截图清单，使用 `python -B collect.py` 生成证据，并核对安装版本、包摘要、签名、进程切换、截图、日志及端口关闭记录。
