# 《山外旅人》6.0 RC 试玩候选验收

**可以开始手机试玩。** 本次是 Mac 历史签名的独立候选，5.11 与 5.12 Windows 试游包继续保留。请先阅读[安装和连接指南](phase60-play.md)。此版本没有经过真人盲玩或实体手机验收。

## 获取与复核

- [独立试玩版 APK](https://raw.githubusercontent.com/godblack3610/AI-phone-game/860e1727fd3903a0de8bc9dc91fab03d98b2294c/MountainTraveler-Phase6.0-RC-Standalone.apk) · [常规版 APK](https://raw.githubusercontent.com/godblack3610/AI-phone-game/860e1727fd3903a0de8bc9dc91fab03d98b2294c/MountainTraveler-Phase6.0-RC.apk) · [成熟档桌面自动试玩录像](https://raw.githubusercontent.com/godblack3610/AI-phone-game/860e1727fd3903a0de8bc9dc91fab03d98b2294c/Journey60.mp4)
- [游戏冻结提交](https://github.com/godblack3610/AI-phone-game/commit/45a2ead51936e37ab38d92766fa815f91b78d24e)基于 5.12 的 `bab9e762ad2bf2a5a9317e31a516194448241916`。使用该提交的干净归档和 `tools/build_mac.py` 导出，证据提交只更改测试工具、报告与证明文件。没有改回 3D 或使用本地小模型。
- [发布文件与校验清单](https://github.com/godblack3610/AI-phone-game/tree/860e1727fd3903a0de8bc9dc91fab03d98b2294c)由独立下载分支保存。三个文件均经 [HTTP 状态](../evidence/phase60/github-status.txt)和[下载流 SHA-256](../evidence/phase60/github-sha256.txt)复核。下载 ZIP 源码不会附带安装包。
- [问题与回归](phase60-checks.md) · [真实云端、费用和恢复](phase60-cloud.md) · [供需、双人和双术平衡](phase60-world.md) · [性能与存档](phase60-performance.md)

| 文件 | SHA-256 |
| --- | --- |
| 独立试玩版 | `318e62d6e1c5464460577729eb5fc332b99453aa366364ee3c371d29e776a7d1` |
| 常规版 | `398e2a0c3e51a977daf015dee3655aafab34e093dda109877d6392a42ce9c04b` |
| Journey60.mp4 | `e112a701a9a8356a2a0f38af584e0823c2c84c491457c418b80d9304a6db994b` |

## Android 安装边界

两款包版本均为 0.6.0-rc / 33，最低 API 24，目标 API 35，含 arm64-v8a、armeabi-v7a 与 x86_64。APK 签名、16 KiB 对齐、非调试清单与安全存储组件存在性通过。清单只声明联网权限。证书 SHA-256 为 `6b4440660401530ecf1a0df7dccf5a9672d29595c578ea453355153de0011283`。见[包名、历史原件和摘要](../evidence/phase60/packages.json)。

1. [全新安装](../evidence/phase60/RCFresh/)使用专用 Android 11 ARM64 模拟器，两个包都从未安装状态到达标题画面。另做了[标题页覆盖试验](../evidence/phase60/RCUpgrade/)，仅证明可安装。
2. [从原始 5.10 直接升级](../evidence/phase60/RCProgress/)使用另一个新模拟器。两款旧包都跳过新手引导、移动、切换前后台、保存。分别对原始 5.10 签名包执行保留数据的安装，版本码 30 → 33。首次安装时间各自不变，均回到折枝驿 8 秒、第 5 代记录、同一任务目标。无卸载、无清数据、无重签。还观察到在[序章第一张来信画面退出](../evidence/phase60/uncommitted-intro/)时，升级后回到标题页，未证明可恢复尚未落档的序章页码。
3. [最初的模拟器观察](../evidence/phase60/android/)来自中间构建，仅作过程证据。[最终模拟器](../evidence/phase60/device/)重新测试了 Android 加密直连、飞行模式、HOME、重启和累计账本。离线重启后已配置不等于已联网，实际发新消息能触发失败保护。最终使用游戏内恢复操作接通，未借用电脑预热网络。模拟器启动有 SwiftShader ColorBuffer 警告，未阻止截图或界面操作，不据此推断真机兼容。
4. 原始 [5.11](../evidence/phase511/packages.json)、[5.12](../evidence/phase512/packages.json) Windows 包名有 `.windows` 后缀，证书为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。缺少对应私钥，不能覆盖，未迁移其存档、连接凭据或累计账本。继续保留原应用。Mac 包升级后的物品、关系、研究与世界状态还通过桌面存档副本核对，不能推断为完整 Windows 原机升级验收。

## 玩家视角和验收边界

- [空档画面与每步触控](../evidence/phase60/first/)由同一开发智能体在新目录根据画面操作。样本 000–033，等待观察时模拟冻结。没有读存档来走路或直接设置目标结果。已知项目背景，因此**独立盲玩仍未完成**。从来信得知自己受公会派遣，先交信、打水、取铃学闪避，主动向夏芒请教冰锥，一起击退北门兽。在浅槽先引水后霜结，过河拿到连雷。沿金色提示绕过树丛，检查鱼纹和干锈，重新铺桥回去交拓片，得到矿石和干粮，转入寻迹。教学中运单邀请与当前目标并列，仍有干扰。宝箱北侧直推容易撞到告示牌或树丛，向左绕行可过。打空后有距离反馈，能辨认为什么没施放。
- 成熟档采用脚本对实际界面发出输入，探索、战斗、研究、异象和自动人物活动见性能报告。没有以时长证明趣味性。三个地区调查和结算主要用受控分支验证。没有以测试夹具代替实模验证。
- 真实云端完成了玩家婉拒后另选目标，以及人工移交行粮导致失败后重新选择路线。桌面和模拟器合计占用 48 次、估算 0.065592 美元，含两条保守预扣。没有供应商账单。没有新增公网服务器。
- 121 分钟成熟档桌面长测平均 30.000 Hz，P99 为 35.236 ms，最长 46.709 ms。无法从这次数据得出原 Windows 重启原因。三个世界各八游戏小时，盐缺口下降约 69.9%，夜潮矿期末余量与高频跑商仍需关注。
- 仍需真人核验横屏安全区域、外接或系统输入法、触控冲突、音量、耗电发热、网络漫游和长时间主观体验。暂停页的“操作说明”可打开“旅途诊断”，只在本机查看。反馈真实问题时优先凭版本、场景、动作和截图复现。
