# 直连联调与费用 · 5.7.2

2026-12-26，官方 DeepSeek、`deepseek-flash`，关闭思考，reasoning_effort 为 low。仅测试该获授权的真实模型，未试其他收费模型。本次没有部署新的服务器。直连请求在游戏的 HTTPRequest 中发出。对照组才启动独立的本机 HTTPS 游戏网关，测试后关闭。

## 最终常规 APK，Android 7.0 模拟器

- 从 4.1 的真实旧档到达灯河镇。在防录屏窗口内先使用无效测试值验证按键与超时，然后通过不打印、不带命令行参数的临时键盘输入授权值。辅助输入只操作隔离测试设备，不在游戏内。无连接码或端口转发。
- [网络预检](../evidence/phase572/android/preflight.txt)显示系统没有 HTTP 代理，官方主机名在 Android 解析到 61.170.82.99 与 183.131.191.171。预检仅发无凭证 HEAD，401 不能证明模型调用成功。另在两个真实请求窗口观察到模拟器直接建立到这两个地址的 TCP 443 连接。[时间线](../evidence/phase572/android/handset.txt)及游戏结果一起构成实测证据。仅对测试时段作此判断。
- [首次验证](../evidence/phase572/android/frame-meter.png)累计 2 次、估算含预扣 $0.000966。强制停止后换进程[冷启动恢复](../evidence/phase572/android/frame-restore.png)，模型、额度和存档 119 保持。随后在公会点击夏芒的「问问打算」。[提出问题](../evidence/phase572/android/frame-chat.png) → [地图回话](../evidence/phase572/android/frame-reply.png) → [采纳 1/1](../evidence/phase572/android/frame-cost.png) → [重开传话查看历史](../evidence/phase572/android/frame-follow.png)。累计 3 次、$0.002272。
- 测试机尝试关闭 Wi-Fi 未成功，系统仍报告联网。改用 Android 模拟器 20,000 ms 延迟，第四次追问没有生效。[切回规则，保留预扣](../evidence/phase572/android/frame-offcost.png)后还原延迟并[手动恢复](../evidence/phase572/android/frame-restored.png)，累计均为 4 次、$0.008664，没有重发。最后[忘记直连](../evidence/phase572/android/frame-cleared.png)，[重启后维持离线](../evidence/phase572/android/frame-after.png)。这是高延迟测试。真实手机彻底断网、蜂窝网络切换和重新接入仍需实测。
- 独立版在第二台模拟器完成安装、启动、进入游戏、打开受保护的连接页和[后台恢复](../evidence/phase572/android/personal-frame-back.png)。没有在第二个安装实例重复输入密钥。没有取得私有文件明文或直接检查芯片安全等级。硬件背书未验证。

## 真实桌面长测

[下载 30 分 45 秒完整录像](https://raw.githubusercontent.com/1148514800/AI-phone-game/412e1eda23842ee282e35777f5f2de846dd7424b/Traveler-5.7.2-Direct.mp4) · [逐次结果](../evidence/phase572/session/summary.json) · [完整时间线](../evidence/phase572/session/events.jsonl) · [录像检测](../evidence/phase572/session/movie.json) · [采样时间](../evidence/phase572/session/frames.csv)

Godot 4.5.1 桌面渲染，真实时间 **1,845.015 秒**，从空白旅程的标题进入序章、结伴、取样、修整种园、远行灯河、鸣铃林、沉钟地宫和群岛。未预置技能、指定角色答案或解锁世界。测试驱动模拟触控和文字输入，忽略桌面窗口失焦，自动规划额外隔开至少 60 秒以控制测试开销，连同探测上限 45 次。录制阶段没有经游戏网关。使用的直连路径与发布版相同，录制在最终界面和少量错误分支修订前启动，非 APK 全时长录屏。

- 54,947 次桌面循环，平均 29.78 次/秒。包含菜单和阅读时间，游戏计时 1,285.33 秒。保存并重读，人物、年表、已完成事项一致，结束无在途请求。
- 9 名人物均有实际请求，25 次现场决策、3 次规划、5 次聊天。33 个游戏请求全部 HTTP 200。26 个采纳，5 个事实已变，1 个格式不符，1 个过期。5 次聊天中采纳 3 次。请求到处理结果中位 1,180 ms，最大 6,054 ms。拒绝的模型回复仍计费。
- 连续无剪辑静音录像 960×540、每秒 6 帧，11,070 张实渲染采样。写盘时采样最大间隔 2.278 秒，恒定帧率编码会局部改变间距。录像帧率不代表手机帧率。
- 驱动见 [capture572.gd](../tools/capture572.gd)。从根目录运行 Godot，参数为 `--path game --resolution 960x540 --audio-driver Dummy --disable-vsync --script ../tools/capture572.gd -- fresh 输出绝对路径 1845 offline`。只有将最后一项改为 live 并通过子进程临时环境提供 MT_PROVIDER_KEY 才访问真实模型，测试会计费。用 [movie572.py](../tools/movie572.py) 传入录制目录、输出视频、证据目录可重编码。

## 两条链路的真实对照

[三轮对话](../evidence/phase572/paired.jsonl)和[自主协商](../evidence/phase572/autonomy.jsonl)用最终常规 APK 的 assets 和同一旧档在桌面运行。见 [paired572.py](../tools/paired572.py)。两路都接受了夏芒首次回答、记忆追问和石遥回答。追问带上一轮记录，两路初次措辞不同，后续上下文因此有差别。最初尝试固定两名不具备规划条件的人物，均未发送，记录为 skipped。

随后使用原议事调度选择人物。两路的两次上下文摘要分别相同。乌澈均提出 teach_gale 协议，夏芒均选择 career_research。记录包含人物状态实际变化、24 游戏秒后的位置差和重读校验。提议传授不等于已经完成教学。该受控测试在请求等待期间暂停推进世界，不能当作实时录制。这里验证了短轮对话记忆和人物长期记录持久化，没有证明所有跨日记忆都准确。

## 费用

以下采用测试时输入每百万 Token 1 美元、输出 2 美元估算，未扣缓存折扣。网关费用取其独立回执。Android 表内含未确认预扣。供应商实际账单没有读取。

| 真实测试路径 | 本地累计次数 | 估算美元 |
| --- | ---: | ---: |
| 开发探测及中断重录前的短跑 | 6 | 0.003418 |
| 连续试玩，输入 46,055，输出 1,305 | 34 | 0.048665 |
| APK 资源直连对照，使用 /v1 | 7 | 0.005736 |
| 同资源经 HTTPS 网关，服务端回执 | 5 | 0.005614 |
| Android 常规包，包括无效值和未决预扣 | 4 | 0.008664 |
| 合计 | 56 | 0.072097 |

合计是测试尝试与估计占用，不表示 56 次均被上游计费。测试账本按隔离环境分开。未把合成 TLS、离线测试、模型列表检查或免费网关状态检查当作真实推理。
