# Phase 5.7.5 调查、额度与网络回归

检验对象是 [c1536f4756817da0d90363582e578f00d87a43b3](https://github.com/1148514800/AI-phone-game/commit/c1536f4756817da0d90363582e578f00d87a43b3) 的 `game` 和 `gateway`。桌面与 Linux 分别从 Git 归档取出源码，且核对了七项网关文件摘要。

本页全是离线规则、合成回复、Mock 网关或本机 HTTPS 回环。**真实供应商请求 0 次，新增真实费用 0**。所有测试使用独立存档和测试账本，未读取个人凭据或用量。图形界面未展示到交互桌面。本页不评价实体手机、Android Keystore、供应商可用性或自然游戏中的模型偏好。

## 调查怎样变成行动

[调查规则](../../game/inquiry575.gd)只把可行路线交给模型，人物可以选择别的差事或拒绝。人物提出同行后仍需玩家答应。新开局引导进行中不主动打断，离线、断网和保留传话额度时由本地规则继续。抵达线索、补给、队友作证、战斗、研究收益和撤回由引擎执行。

| 验证 | 实测 |
| --- | --- |
| [调查与边界](net/inquiry575.txt) | 33 项通过。测试显式设置出发时机、行粮等前置条件，并注入模拟选择。弥朔查鸣铃林、岫查白帆渡、石遥查溪谷，均走到两处现场、返回并保存。 |
| [连续证据](net/inquiry575.txt) | 石遥在游戏时间 125 秒出发，146.8 秒到鱼骨刻痕，保存重载后 153.8 秒核实逆泉眼，167.9 秒完成回程。主角自己的谜题仍可完整游玩。 |
| [共同调查](net/inquiry575.txt) | 测试脚本收到邀约后接受，跟随角色移动和挥剑。对方从零行粮开始，先会合，再汲水、做饭，现场才写入共同经历和返程记录。拒绝时保留 AI 独行路线，重载仍记得拒绝时的线索进度。 |
| [撤回与失效](net/inquiry575.txt) | 受阻时不发报酬，本季可改查其他线索。供给变化、新发现、虚报收获、台词与路线冲突、篡改地点及伪造有偿结算均被拒绝。 |
| [额度与协商](net/allocation575.txt) | 17 项通过。两个调用名额下，首个合成回复经直连客户端进入实际调查队列，最后一次留给手动传话。重启后余额仍为零。只有同一世界、同一对人物、同一轮的答复可越过较长的自动调度间隔，短冷却、每分钟上限、手动恢复及传话预留仍生效。 |

两种协议的调查提示覆盖独行和同行。这里验证的是可选行动、协议和执行结果，不能用合成选择推断云端自主邀约率。

## 同一位乌澈，不同的一次出发

[合成起始存档](net/route-root.sav) · [原始时间线](net/route_contrast575.txt) · [脚本](../../tools/route_contrast575.gd) · [摘要与重复运行校验](net/manifest.json)

将同一份 53,584 字节的测试存档复制到两个独立目录。起始时钟设置为 125 秒，乌澈有两份行粮、初始风刃、零熟练度。两条路线在出发时都合法，各分支仅注入一次不同的调查选择，随后零玩家输入，按每步 0.1 秒推进 600 游戏秒，在第 120、300、600 秒分别完整保存和冷重载。两条路线实际走过的地形、遭遇和后续机会都可能不同。26 项断言通过，用归档样本重放后整份输出的 SHA-256 一致。

| 观察 | 首次查鸣铃林 | 首次查溪谷 |
| --- | --- | --- |
| 首次回程 | 第 74.9 秒。哑铃树、悬钟桩均已核实。乌澈会用风刃，写下进阶笔记。 | 第 42.6 秒。鱼骨刻痕、逆泉眼均已核实。没有因查到火球相关印记而凭空学会火球。 |
| 后续线索 | 回程时剩溪谷。600 秒时仍由乌澈保有鸣铃林两处记录。 | 回程时剩鸣铃林。600 秒时另亲见哑铃树，尚未核实悬钟桩。 |
| 第 600 秒 | 共 5 趟，风刃熟练度 3，有笔记，已进阶。社会角色为领队，目标与远羽团有关。 | 共 5 趟，风刃熟练度 3，没有笔记，未进阶。社会角色为研究者。 |

两人的技能差异有可查的笔记前提。社会角色是此次同档分支观察到的连带差异，不保证选某条路线就会成为领队。原始记录里的 `review_if_due` 和 `unresolved_if_free` 分别表示如果现在复盘、如果现在有空时的候选项。只有 `role`、`purpose` 和实际任务记录代表已生效状态。该实验是加速本地规则对照，没有计入连续试玩时间。

## 桌面结果

[完整清单及工具摘要](net/desktop.json) · [测试脚本](../../tools/network575.py)。运行环境为 Windows、Godot 4.5.1、Python 3.13.13、OpenSSL 3.5.6。各行计数单位按原套件保留，有重叠的重复执行未合计。文本日志统一行尾并移除终端色码与行末空格。

| 路径 | 通过情况 |
| --- | --- |
| [直连与账本](net/direct572.txt) · [协议](net/direct_prompt.txt) · [历史收据](net/rc571.txt) | 39、78、6 项，覆盖初始预算、保守预扣、无额度、过期回复和服务恢复。 |
| [双通道](net/ai573.txt) · [诊断与恢复](net/ai574.txt) | 26、71 项，覆盖同人去重、多人物并发、拒绝原因、429 冷却、后台和锁定后重启。 |
| [普通 Mock](net/network.txt) · [慢速 Mock](net/slow.txt) | 各 44 项。350/1040 ms 的本机服务延迟，取消任务后网关在 386/1083 ms 释放人物。新指令优先，暂停期间不改世界，恢复后不重复执行。 |
| [历史协议对照](net/parity.txt) · [调查对照](net/inquiry_parity.txt) · [四位岛民](net/agent_parity.txt) | 24 组历史与合成提示、1198 条解码结果、2 组调查和 4 组岛民场景无差异。另测 6 种模拟供应商故障与 6 个重复请求 ID，未重放或二次计费。 |
| [HTTPS 传输](net/transport.txt) | 21 项。临时 CA 仅用于隔离工程，不修改系统信任库。不信任的证书和预算不足均为 0 POST。302 未跟随，取消及断流保留预扣，乱序回执独立结算。 |
| [延迟 9 秒](net/tls9.txt) · [延迟 20 秒](net/tls20.txt) | 每轮 19 项客户端断言。9 秒组在 7501 ms 处理超时，20 秒组在 7506 ms 处理超时，最大轮询间隔分别为 13 和 31 ms。服务端各看到初始检查、延迟、断流、新消息共 4 次 POST，恢复探测仅做 TLS 握手。日志里的 mbedTLS 断流来自主动断开测试。该间隔不能视作游戏帧时间。 |

## 网关与平台差异

[Windows 全量](net/windows.txt) 运行 69 项，66 通过。其余三项依赖 POSIX 私有文件模式。两项所有者配置测试因父目录权限检查拒绝写入，一项证书配对测试读取到 0666，期望 0600。保留失败与堆栈，未修改权限要求。

[最终 Linux 全量](net/linux.txt) · [内核与镜像](net/linux.json) · [历次对照](net/linux-runs.json)

在 Alpine Linux x86_64、Python 3.12.16、OpenSSL 3.5.10、非特权 UID 1000 的环境，临时目录为 0700。QEMU 使用 2 个虚拟 CPU、640 MiB 内存，关闭外部网卡，只启用本机回环。最终提交重新执行私有权限 3/3、全套 69/69，后者耗时 33.866 秒。

**保留的失败记录**。较早的 40224b1 与最终 c1536f4 两个提交的 `gateway` 树相同，Git 对象均为 `4e1f0560cd2bc5f338b665f345c1ae5b2406fedb`。两次[默认调度 1](net/linux-attempt1.txt)、[默认调度 2](net/linux-attempt2.txt) 的权限专项都通过，全量均有一项 [test_standalone_tls_service](../../gateway/check_phase23.py#L132) 未在 10 秒内等到测试子进程监听。客户端收到 Connection refused。

随后仅对子进程限定宿主核型，不改游戏、网关、测试或超时。后三个实验启动镜像 SHA-256 相同。全量结束后额外启动 Python 计时导入网关入口，结果如下。

| QEMU 所用宿主处理器 | 全量 | 单独导入网关入口 |
| --- | --- | --- |
| [性能核 0–15，40224b1](net/linux-attempt3.txt) | 69 通过 | 5.07 秒 |
| [能效核 16–27，40224b1](net/linux-attempt4.txt) | 68 通过，同一监听超时 | 12.55 秒 |
| [性能核 0–15，c1536f4](net/linux.txt) | 69 通过 | 5.74 秒 |

在低速软件仿真中，单独导入服务模块的时间就可能超过 10 秒。这能解释重现的启动超时。诊断导入是额外进程，未直接测量失败那次服务的内部阶段。无法据此推断真实服务器启动速度。Windows 上同一 TLS 服务测试通过。

## 复测

Windows 在包含本报告和测试工具的交付分支根目录运行。需要安装 Godot 4.5.1、OpenSSL、带 pywin32 和 cryptography 的 Python，以及按 `gateway/requirements.txt` 安装的虚拟环境。使用新的输出目录。工具会复制冻结提交，隔离用户目录并启用后台桌面。新增的额度测试脚本随证据提供。

```powershell
python -B tools/network575.py --ref c1536f4756817da0d90363582e578f00d87a43b3 --godot "C:\Godot\Godot_v4.5.1-stable_win64_console.exe" --venv "tmp\gateway\.venv" --out "$env:TEMP\net575-new"
```

同档分支复测时，将 `--path` 指向测试脚本打印的 Scratch 下已导入的归档游戏目录，请先把 Scratch 路径赋给 `$scratch`，把测试脚本和样本用绝对路径传入。

```powershell
$test = (Resolve-Path tools/route_contrast575.gd).Path
$save = (Resolve-Path evidence/phase575/net/route-root.sav).Path
& "C:\Godot\Godot_v4.5.1-stable_win64_console.exe" --headless --path "$scratch\archive\game" --script $test -- $save
```

Linux 使用相同提交下的源码和历史输入，在非特权用户、可用 loopback 的临时环境执行。测试依赖已安装，临时目录支持 0700。下面三项是后续 69 项全量套件的子集。

```sh
export MT_MODE=mock
python3 -B -m unittest -v gateway.test_rc57.RCTests.test_private_pair gateway.test_rc571.RC571.test_owner_files gateway.test_rc571.RC571.test_owner_credential_loading
python3 -B -m unittest -v gateway.test_app gateway.test_rc57 gateway.test_rc571 gateway.test_usb56 gateway.check_phase40 gateway.check_phase32 gateway.check_phase31 gateway.check_phase231 gateway.check_phase23 gateway.check_phase21 gateway.check_phase20
```
