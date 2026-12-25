# 《山外旅人》Phase 5.5 开发与验收

基线为 `codex/phase-5.4` 的 `95f693e`，工作分支 `codex/phase-5.5`。交付 2D 正式版 0.5.5，Android versionCode 19。保留原九名核心人物、普通居民、既有地图、装备、术典、贸易、组织、小队和引导。历史 3D 分支保持原状，5.2 实验分支仍为 `1c1d1f6`。

[长期人生与承诺](agent55.md) · [故事实例](stories55.md) · [世界对照](worlds55.md) · [模型与费用](models55.md) · [手机连接](gateway55.md) · [Android 构建](android.md) · [测试证据](../evidence/phase55/)

## 从哪里开始试玩

公会内点「人间见闻」，看一件事怎样从商议走到结算。有人求助时可点名字传话，或接受送粮并跟随地图路标。靠近后确认交付。晚到时对方可能已从别处得到补给。回到人物档案可看其心愿、选择旁观或直接交谈。海岛上遇到邀请时，也可以当面回应后共同探索。

本次没有扩图。主要改动为人物生涯复盘、阶段上限和回执、按参与者保存的履约历史、真实事件串联、互助和违约后果、角色页与导航、手机网关额度显示。职业仍需落在游戏支持的能力上，收入、技能和关系由引擎在真实行动后结算。

## 连续游戏记录

[接触表](../evidence/phase55/contact.jpg) · [触控轨迹](../evidence/phase55/route.json) · [完整日志](../evidence/phase55/play.log) · [事件明细](../evidence/phase55/play-stories.json) · [终局事件簿](../evidence/phase55/society.json)

使用 Godot 4.5.1、macOS 桌面和旧档副本。通过 [录制驱动](../game/tests/play55.gd)向游戏窗口注入触摸、拖动和多点输入，结合实际画面查看与调整。未使用真人受试者。驱动屏蔽录制窗口失焦暂停，在正常世界时钟和真实请求下运行。使用旁观功能跟随人物的时间占比较高，能观察离屏活动，不代表玩家手动战斗 35 分钟。

| 录像约时 | 画面与实际结果 |
| --- | --- |
| 00:00 至 01:20 | 读入白帆渡副本，接受岫的邀请，探索书房、寄信、出售月盐和传话 |
| 01:20 至 03:10 | 跟随晚禾，走访两座灯龛，战斗、施法、取得潮帆记录 |
| 03:10 至 09:50 | 翻阅见闻，旁观砚灯、涟青、乌澈、陶茵等人，回到盐田与渡口。另有山道运粮与共同承运 |
| 09:50 至 15:50 | 观察远行，追问岫、进食、卖盐、分队、乘船回驿，北门战斗、冰桥和雷纹宝箱 |
| 15:50 至结束 | 跟随多名人物、查看见闻和承运，记录协商、未能履约、阶段目标复盘及其他世界活动 |

完整 MP4 为 640×360、30 fps、35 分 15.63 秒。驱动执行 63,450 帧，录制器含启动阶段共 63,469 帧。实际运行 2,115.09 秒，扣除菜单后世界时钟前进 1,810.2 秒。全片经 FFmpeg 解码检查。日志有 3 个找不到对应按钮的触控尝试，分别是加入、交互和冰术。没有为它们伪造操作成功。首轮在 21 分 38 秒时提前退出并报清理警告，具体外因未确认。[首轮日志](../evidence/phase55/interrupted.log)单列，交付视频从头独立连续录制，无拼接。

重测中有 523 个事件节点、162 页事件。91 页兑现、60 页记录结束、4 页到期、3 页拒绝、2 页未达成、2 页仍有承诺。页数包含个人运单与行会记录。结尾有 5 对长期搭档。71 次定时检查的灯铢总量为 2622、盐贝总量为 2416。终局存档成功，人物与事件簿重新加载一致。

## 回归与修正

- [离线游戏测试](../evidence/phase55/regression.txt) 42 项通过。包含全新开局引导、旧档、战斗、联机状态、角色扩展、账本和多世界。剧情连续录像从旧档开始，新手流程另做功能回归和 Android 续玩。
- [同档分支](worlds55.md)三组各两个世界，每个运行 20 游戏分钟。另有三个无人操作的长世界，各运行一游戏小时。两组同档实验还使用了真实云端进行短时重复。无干预长测仍发现职业偏好集中，不能保证每个人在每个世界都走向不同人生。
- [网关测试](../evidence/phase55/gateway.txt) 53 项通过。完整录像有 74 次真实请求，其中 63 次通过游戏端检查。全阶段 156 次真实请求。余额实测净减少 0.21 元人民币，测试用网关已关闭。调用预算、失败样本、结算与验证边界见模型报告。
- 人物页加入心愿后曾挤掉旧远行记忆，模拟器还发现了[重复文字](../evidence/phase55/lian.png)。已调整优先顺序并[重新检查](../evidence/phase55/lian-fixed.png)。生涯权重初版也使陶茵过早改变行程，影响早期送货与当面汇报。开局保留原有优先级后，相关 56 个断言通过。
- 旧测试曾允许仅观察、拿盐或休息也能申请净赚三贝。新测试检查这类方案在起步前被拒。故障注入、过期、第三人补给、存档链损坏和重复交粮由[专门回归](../evidence/phase55/social55_test-game.txt)验证。

## Android

[签名](../evidence/phase55/signatures.txt) · [安装](../evidence/phase55/install.txt) · [旧档](../evidence/phase55/old-slot.png) · [最终复载](../evidence/phase55/final-reload.png) · [模拟器见闻](../evidence/phase55/news.png) · [本机 Mock](../evidence/phase55/mock-connect.png)

本机 0.5.4 与 0.5.5 证书 SHA-256 相同，v2、v3 和 zipalign 校验通过。Harbor 模拟器覆盖安装保留第 67 代存档。修正 UI 后再次覆盖，继续至第 91 代并冷启动复载。检查了引导、移动、交互、见闻翻页、查看人物、旁观和本机 Mock 两次计划请求。日志有缓存着色器重新编译警告。未验证实体手机或 Windows 历史密钥对应的覆盖路径，不建议卸载旧版。APK 未包含测试脚本、私钥、模型权重或供应商凭据。

真实模型在桌面完成。没有授权公网主机与公开证书，手机公网到模型的完整链路、断网移动场景和实体机长期发热未实测。见[部署与验证清单](gateway55.md)。

## 复现

在根目录准备 Godot 4.5.1、Python 3.12 与网关依赖后执行以下命令。回归默认不产生付费请求。

```sh
godot --headless --path game --import
GODOT=godot python3 tools/check55.py --long
python3 -m unittest -v gateway.test_app gateway.check_phase20 gateway.check_phase21 gateway.check_phase23 gateway.check_phase231 gateway.check_phase31 gateway.check_phase32 gateway.check_phase40
python3 tools/build_mac.py
```

录制可在空目录放置名为 touch.json 的触控轨迹副本，使用如下命令离线重放。不同世界的按钮可用性和人物时间线会变化。真实复跑需另行配置授权的测试服务和费用上限，测试器使用 127.0.0.1 的 18155 端口和仅用于游戏的 MT_TEST_TOKEN，末尾追加 model 才启用真实网关。

```sh
mkdir -p tmp/replay55
cp evidence/phase55/route.json tmp/replay55/touch.json
godot --resolution 640x360 --fixed-fps 30 --disable-vsync --write-movie "$PWD/tmp/replay55/movie.avi" --path game --script tests/play55.gd -- "$PWD/evidence/phase52/harbor51.sav" "$PWD/tmp/replay55" 2115
```

本地交付在 `dist/Phase5.5`，包含源代码 ZIP、APK、连续录像和 SHA256SUMS.txt。源代码包内附报告和脱敏测试记录。
