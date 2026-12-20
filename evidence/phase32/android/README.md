# Android 7 模拟器覆盖安装与小队验收

本轮使用上次已关机的 Sorrel 专用 AVD 的完整副本，Android 7.0 API 24、x86_64、单核 TCG、SwiftShader，横屏 768 × 432。应用包名为 `org.mountaintraveler.snowgarden.phase2`。从版本 0.3.1 经 `pm install -r` 原位升级，未清空数据、切换旅程或编辑存档。

## 覆盖安装

|操作记录|版本|版本码|APK 字节数|SHA-256|
|---|---|---|---:|---|
|[升级前](baseline/actions.txt)|0.3.1|9|95085303|56f09dd415bb280e3fb403875263811c9284758c9d719488b5e27aca88b00b4e|
|[升级后](release/actions.txt)|0.3.2|10|95147271|8b3afee5d2ae5529bb91999b533b75d5ef8471cf0ac2125b10c98fe700e3a9f5|

在模拟器开机后首次启动 3.1 时，[Android 系统进程无响应](baseline/02-pause.png)提示覆盖了游戏。强停游戏后提示仍在模拟器桌面。点「Wait」后再冷启 3.1，取[第二次暂停页](baseline/04-pause.png)作为比对基准。

两个版本的设备端 base.apk 回读哈希分别与发布包一致，Android 报告的首次安装时间均为 2026-12-20 03:22:55。[升级前](baseline/04-pause.png)和[升级后](release/02-pause.png)的暂停画面字节完全相同。两次显示旅程二、灯河镇、0 分 58 秒、存档 48，下一步风轮火札。继续旅途后，[石遥仍在队伍](guild/03-resume.png)，地脉与火球仍在原位置。

## 游戏操作

1. 从[冒险者公会](guild/04-guild.png)进入[小队委托](guild/05-roster.png)。[委托卡](guild/05-roster.png)显示火塘存粮 2 份，余 2 只魔物，赏金 6 灯铢。[风闻录](guild/06-rumors.png)显示第 58 秒发布「山道运粮」。第 59 秒陶茵找到弥朔商议。
2. 回到旅途，观察场上提示从[碰面商议](team/07-field.png)变为[查看协商](team/08-activity.png)，随后出现[公会邀请](team/09-invite.png)。[公会](team/10-guild.png)标明陶茵为领队、弥朔为队员。[冒险队面板](team/11-squad.png)提示已有同行伙伴，需要先离开原队伍才能加入。全程保留石遥同行，未实际入队。
3. 在风闻录点[更早一页](rumors/13-older.png)、[较新一页](rumors/14-newer.png)。第 63 秒陶茵提议由她领队、全队平分并教弥朔火球，第 67 秒弥朔同意、学会火球，两人结伴。翻页后返回的截图与[首次打开](team/12-story.png)一致。
4. 点[旁观小队](rumors/15-roster.png)，看到[备粮集结](rumors/16-watch.png)、[两人出发](route/18-road.png)、[陶茵施放火球](route/21-combat.png)、[返程](route/22-battle.png)和[回驿完成](route/25-home.png)。旁观时点右下角公会，返回小队委托。[行动记录](route/29-combat-log.png)显示第 79 秒出发、第 95 秒弥朔击退岩背兽、第 96 秒陶茵击退荧刺蛾。[分赏记录](route/28-record.png)显示第 97 秒返程、第 112 秒完成。火塘补满，陶茵得到两份行粮，陶茵与弥朔[各分得 3 灯铢](route/27-result.png)。[弥朔人物页](route/31-mi.png)显示冰锥、火球以及共同完成一单的经历。

5. [暂停](route/33-pause.png)后强制停止应用，再[冷启动](return/34-pause.png)。两次均显示旅程二、灯河镇、1 分 54 秒、存档 85，下一步风轮火札。这两次的画面有 3,604 个像素不同，暂停面板矩形内的最大单通道差值为 3。[委托完成状态](return/37-result.png)、[风闻录分赏记录](return/38-story.png)、[弥朔的火球与共同经历](return/40-mi.png)仍在。[石遥](return/42-shi.png)仍同行，保有地脉、火球和对旅人的好感 +2。

## 范围与复测

[冷启动后诊断](return/actions.txt)从本次保留的系统日志中识别到游戏进程 2673、3030、3361，未检测到游戏崩溃、游戏 ANR 或 Godot 错误标记。测试覆盖了本地规则下的自动协商、传授、结伴、讨伐、分配及玩家旁观。玩家自行领队、接受或拒绝邀请、队伍进行中强停恢复等路径未在本设备验证。

[端口与启动参数](ports.txt)记录 ADB 5071、模拟器 5600 和 5601 的回环监听以及来宾网络 `restrict=on`、DNS `127.0.0.1`。本次游戏使用本地规则，未接入模型或公网网关。宿主模拟器工具启动时提示版本过旧并刷新了更新检查时间，未审计宿主机网络流量。未测实体机和 ARM 性能。

[截图摘要](comparison.txt)记录经目视核对的 39 张原始 PNG 的哈希和暂停页差异。动作日志也包含启动过渡帧与系统桌面截图的哈希，证据目录不收录过渡帧、桌面画面、完整系统日志、模拟器磁盘或游戏私有文件。

复测须使用同状态的已关闭 3.1 专用测试 AVD、两版 APK、本地 Android SDK、Python 3.11 或更高版本、NumPy 和 Pillow。将本目录脚本及 `target.sha256` 复制到独立工作区的空目录 `tmp/mobile32`，上次专用 AVD 位于 `tmp/mobile31/avd`，工具位于 `tmp/android`。进入 `tmp/mobile32` 执行以下命令，按实际画面逐步确认。运行速度、事件及人物位置会影响出现的内容，必要时调整等待时间。计时只在回到旅途后推进。

```powershell
.\clone.ps1
.\boot.ps1
python -B run.py baseline boot verify
.\ports.ps1
python -B run.py baseline launch shot:04-pause stop
python -B run.py release install verify launch shot:02-pause
python -B paths.py guild '542,349,03-resume' wait=5 '685,86,04-guild' '451,304,05-roster' '436,61,06-rumors'
python -B paths.py team '692,61,07-field' wait=30 shot=08-activity
python -B paths.py team wait=13 shot=09-invite '685,86,10-guild' '451,304,11-squad' '436,61,12-story'
python -B paths.py rumors '645,371,13-older' '372,370,14-newer' '317,61,15-roster' '377,369,16-watch' wait=7 shot=17-route
python -B paths.py route shot=18-road
python -B paths.py route shot=19-advance wait=10 shot=20-approach wait=10 shot=21-combat
python -B paths.py route shot=22-battle wait=7 shot=23-watch
python -B paths.py route shot=24-crossing
python -B paths.py route wait=8 shot=25-home '686,390,26-guild' '451,304,27-result' '436,61,28-record'
python -B paths.py route '645,371,29-combat-log' '317,61,30-back' '340,199,31-mi' '612,74,32-town' '722,34,33-pause'
python -B check.py route
python -B run.py return stop launch shot:34-pause
python -B paths.py return '542,349,35-resume' '685,86,36-guild' '451,304,37-result' '436,61,38-story' '317,61,39-roster' '340,199,40-mi'
python -B paths.py return '612,87,41-town' '70,86,42-shi'
python -B check.py return
python -B run.py return stop shutdown
.\ports.ps1 -Closed
```

将本次报告、截图清单 `shots.txt` 和比较清单 `pairs.txt` 复制到复测目录并按本轮实际记录更新，运行 `python -B collect.py` 整理审核通过的画面。运动场景的等待间隔包括目视检查时间，复测应以画面为准。若开机时出现系统提示，待系统恢复后重新启动应用取基线。
