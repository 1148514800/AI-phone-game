# Phase 5.7.5 地区回忆修复后网络复验

最终源码 [51fdc7248b52c70afa63d24ffbcbb46b3799e52f](https://github.com/1148514800/AI-phone-game/commit/51fdc7248b52c70afa63d24ffbcbb46b3799e52f) · [本次结果](net-final/desktop.json) · [源码和证据校验值](net-final/manifest.json) · [前一候选记录](network.md)

**本次没有真实供应商请求，新增真实费用为零。** Windows 重新提取本次提交，使用 Godot 4.5.1、独立测试存档和账本，程序在非交互桌面以无窗口方式运行。覆盖本地规则、客户端拦截的模拟回包、Mock 网关及本机 HTTPS 服务。没有新的手机实测或云端采纳率样本。只有 Linux 的纯网关结果按相同源码沿用。

## 地区回忆从提问到入账

[请求级测试](net-final/place-envelope.txt) 的 20 项断言通过。测试把石遥放到相应现场生成观察记录，通过游戏传话队列发问。直连客户端在真正发起 HTTP 请求之前由测试替身拦截，随后注入合成回复，保留真实的上下文生成、回包校验和本地结算流程。每例使用独立的合成配置与账本。

| 询问溪谷亲历时的场景 | 结果 |
| --- | --- |
| 只回答鸣铃林的哑铃树 | `fact_conflict`，丢弃错区回答 |
| 回答亲见的鱼骨刻痕与逆泉眼 | `ok`，记录一次 |
| 先答逆泉眼，再明确说明白帆渡见过沉船肋骨 | `ok`，可分地叙述 |
| 发出提问后人物补齐第二处印记，原回复才返回 | `facts_changed`，原回复失效 |

四次请求的模拟用量回执各结算一次。拒绝的两条回复均未写入人物对话，也未成为客户端最新发言。每次仅调用一次拦截点。

[九组双协议对照](net-final/places-parity.txt) 覆盖溪谷、鸣铃林、白帆渡，每个地点分别构造 0、1、2 条亲见记录。两条路径生成的消息相符，均保持目标地点、亲见记录和共研信息。这里验证了结构化范围及典型措辞。当前判断依赖地名、提问关键词和词句规则，对省略地名、指代、多地比较及未覆盖的表达，仍需后续玩家和真实模型复验。

## 网络与额度

| 本次重新执行的套件 | 结果与范围 |
| --- | --- |
| [连接与用量](net-final/direct572.txt) · [格式](net-final/direct_prompt.txt) · [历史回执](net-final/rc571.txt) | 39、78、6 项通过，覆盖输入检查、预扣、乱序回包、重启与过期事实。 |
| [并发](net-final/ai573.txt) · [故障分类](net-final/ai574.txt) | 26、71 项通过，包括双通道、同人去重、429 退避、取消、弱网和后台恢复。 |
| [自动调度与手动预留](net-final/allocation575.txt) | 17 项通过。仅剩两次时可先自动调查，再手动传话一次，重启后余量仍为零。同轮协商答复也受全局上限、短冷却及恢复状态制约。 |
| [普通 Mock](net-final/network.txt) · [慢速 Mock](net-final/slow.txt) | 各 44 项通过。设置 350/1040 ms 延迟，取消后 394/1090 ms 释放人物。旧回复未覆盖新命令。 |
| [协议回归](net-final/parity.txt) · [岛民](net-final/agent_parity.txt) · [遗迹邀约](net-final/inquiry_parity.txt) | 24 组提示、1198 条模拟解码结果、4 组岛民规划和 2 组调查提示一致。6 组重复请求未重放。 |
| [HTTPS 传输](net-final/transport.txt) | 21 项通过。临时信任仅在隔离测试工程内生效。默认不信任的证书和不足的预算均未产生业务 POST。302 未跟随，断流未重复提交。 |
| [延迟 9 秒](net-final/tls9.txt) · [延迟 20 秒](net-final/tls20.txt) | 各 19 项客户端断言通过。两次都在 7501 ms 处理超时，最大轮询间隔分别为 8 和 9 ms。两轮服务端均只收到检查、延迟、断流、新消息共 4 个 POST，无 GET 或重放。日志内 mbedTLS 错误来自主动断流。轮询间隔不代表手机帧时间。 |

各套件部分场景重叠，未合并计数。以上回环延迟、套件运行时间与正式供应商延迟分开记录。

## 调查、协商与同档成长

- [遗迹调查 33 项](net-final/inquiry575.txt) 和 [旧玩法 75 项](net-final/relics56.txt) 通过。模拟选择后的实际走路、会合、备粮、受阻改道、拒绝、玩家独立谜题、首领阶段、结算及冷重载均有覆盖。
- [公会协商 49 项](net-final/parley32.txt) 通过，覆盖发言身份、条款变更、拒绝、教学与延迟回包。另做岛民本地决策对照，使用 [8 次规则选择](net-final/parley53-input.json) 实际执行，4 次同意、4 次暂缓。8 次[执行与存档结果](net-final/parley53-outcomes.json)均和双方约定吻合。
- [乌澈发展对照](net-final/route_contrast575.txt) 使用[既有合成起始档](net/route-root.sav)做两次完整重放，分别通过 26 项。每次只在开头指定不同的合法调查路线，之后各推进 600 游戏秒并分别冷重载三次。两条路线最终均完成五趟冒险，风刃熟练度均为 3。查鸣铃林的分支取得笔记并进阶，查溪谷的分支尚未进阶。两次输出与前一候选的同档输出 SHA-256 一致。该对照属于加速规则实验，未计入连续试玩。

## 平台差异与证据复用

[本次 Windows 网关](net-final/windows.txt) 运行 69 项，66 项通过。其余三项要求 POSIX 文件权限。所有者配置的两项测试因父目录权限检查拒绝写入。私有证书配对测试报告权限 0666，要求为 0600。失败和完整堆栈保留在日志中。

[前一候选 Linux 实测](net/linux.txt) 的三项权限专项与 69 项全量均通过，三项已包含在全量内。本轮未再启动 Linux。两个提交的 `gateway` Git 树都是 `4e1f0560cd2bc5f338b665f345c1ae5b2406fedb`，比较了 7 个网关文件的 SHA-256 及历史输入对象，见[清单](net-final/manifest.json)。[历史核型对照](net/linux-runs.json)保留了慢速软件仿真中独立 TLS 服务未能在 10 秒内监听的三次失败。历史 Linux 结果仅适用于相同的 Python 网关代码。

## 复测方法

使用带本报告及测试工具的交付分支，在仓库根目录执行。Windows 测试环境需要 Python、pywin32、cryptography、OpenSSL、安装了 `gateway/requirements.txt` 的虚拟环境和 Godot 4.5.1。使用新的输出目录。测试工具复制冻结提交并隔离用户目录。

```powershell
$godot = "C:\Godot\Godot_v4.5.1-stable_win64_console.exe"
python -B tools/network575.py --ref 51fdc7248b52c70afa63d24ffbcbb46b3799e52f --godot $godot --venv tmp/gateway/.venv --out "$env:TEMP\net575-final-new"
```

将打印的 Scratch 目录赋给 `$scratch`，其余专项使用同一归档。岛民协商样本使用此前生成的本地规则选项回放，日志按 UTF-8 归一化行尾、移除控制色码及行末空格，掩去本机临时目录路径。

```powershell
$archive = Join-Path $scratch archive
$evidence = (Resolve-Path evidence/phase575/net-final).Path
$fixture = Join-Path $archive evidence/phase52/harbor51.sav
$env:MT_MODE = "mock"
& $godot --headless --path "$archive/game" --script "$evidence/place-envelope.gd"
& "$archive/tmp/gateway/.venv/Scripts/python.exe" -B "$evidence/places-parity.py" $archive $godot
& $godot --headless --path "$archive/game" --script res://tests/parley32_test.gd
& $godot --headless --path "$archive/game" --script res://tests/relics56_test.gd -- $fixture
& $godot --headless --path "$archive/game" --script res://tests/parley53.gd -- $fixture "$scratch/replayed.json" "$evidence/parley53-input.json"
& $godot --headless --path "$archive/game" --script (Resolve-Path tools/route_contrast575.gd).Path -- (Resolve-Path evidence/phase575/net/route-root.sav).Path
```
