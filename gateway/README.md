# 山外旅人的规划网关 · Phase 2.1

游戏默认离线。连接后，石遥、弥朔、乌澈、夏芒和陶茵可以轮流请求模型选择路线、途中调整、向玩家提议或回答问题。人物会带上自己的目标、性格、物资、附近危险、同伴能力、关系与相关记忆。即使没和玩家组队也能主动发起。寻路、战斗、实际交易、发现归属和保存均在本地执行。

## 在游戏中确认连接

打开暂停页的连接面板，填写可信网关的域名和游戏令牌。例如填 `travellers.example.org:8443`，游戏会补上 `https://`。也可以让服务管理员通过安全渠道提供一行连接码，域名和游戏令牌之间留一个空格。将地址栏留空，整行粘贴到隐藏的令牌栏，确认域名可信后连接。游戏只在本次运行中保留令牌，选择「离线玩」可断开。不要填供应商密钥，不要将含令牌的连接码发到公开群组或写入网址。

有独立 HTTPS 服务时手机无需连接电脑。连接面板会展示该账户可用的模型和模式。连接检查免费，进入世界后自主计划和主动交谈可能计费。服务会把必要的人物状态、处境、候选行动、记忆和对话输入发给配置的模型，请勿输入隐私信息。

| 显示 | 含义 |
| --- | --- |
| 本地规则 | 未配置网关。五名人物照常行动，明确的离线命令仍可执行 |
| 正在验证网关 | 正在检查地址、测试账户、协议版本和可用动作，无模型费用 |
| 模拟 Mock | 本机或测试服务器给出固定的模拟建议，不调用供应商 |
| 云端已配置 · 未调用 | 网关声明已配置供应商，尚未收到可核验的云提议 |
| 真实云端 | 这次连接已收到与实际请求 ID 匹配、附有效令牌用量的云端提议。信任边界是自管网关和它配置的供应商 |
| 规则 · 错误原因 | 令牌无效、额度耗尽或网络异常。网络异常后暂停主动请求 30 秒，手动商量可重试。鉴权失败或额度耗尽时请核查后重新配置 |

## 独立 HTTPS 网关

使用一台受控服务器、指向服务器的域名、手机系统信任的域名证书完整链和对应私钥。密钥、证书和账本均置于源码目录以外，限制为服务账户可读，账本目录需可写。保留账本可延续各测试账户的累计限额。用自己的服务管理器注入下表的供应商与账户配置，运行单个进程。仅在受控服务器上使用供应商密钥，不在命令行、客户端或分享给玩家的文件中记录它。

下例在已设置模型、密钥、计价、测试账户和 `MT_DB` 的 Linux 服务器上执行。替换本例的证书路径，在防火墙中只开放需要的 TLS 端口。服务端 TLS 入口拒绝将 Mock 绑定到公网。

```sh
python3 -m venv /srv/travellers/venv
/srv/travellers/venv/bin/python -m pip install -r gateway/requirements.txt
export MT_MODE=cloud
export MT_BIND=0.0.0.0
export MT_PORT=8443
export MT_TLS_CERT_FILE=/etc/travellers/fullchain.pem
export MT_TLS_KEY_FILE=/etc/travellers/privkey.pem
/srv/travellers/venv/bin/python -m gateway.serve_https
```

证书续期后重新启动服务。已有 HTTPS 反向代理时，也可以把它转发给仅监听服务器本机的 Uvicorn，保留 `Authorization` 和 `X-Mountain-Nonce` 两个头，关闭请求正文与凭证日志。公网服务需要由部署者提供域名、证书和运行环境。随包没有共享账户。

## 本机测试

在仓库根目录运行以下 PowerShell 命令。使用 Python 3.11 以上，测试环境为 3.13。

```powershell
python -m venv tmp/gateway/.venv
$py = 'tmp/gateway/.venv/Scripts/python.exe'
& $py -m pip install -r gateway/requirements.txt
$env:MT_MODE = 'mock'
& $py -m unittest discover -s gateway -v
& $py -m uvicorn app:app --app-dir gateway --host 127.0.0.1 --port 8787 --workers 1
```

桌面游戏里填 `http://127.0.0.1:8787` 和测试令牌 `mountain-local`。客户端仅允许回环 HTTP 或 HTTPS。与夏芒同行，走近未查验的铜管，或在附近说“去探路”。也可试试“守住这里”和“你怎么知道该撤退？”。第二句不会触发撤退。按 Ctrl+C 停止服务。

已授权 USB 调试的测试手机可通过 `adb reverse tcp:8787 tcp:8787` 使用回环地址，测试完执行 `adb reverse --remove tcp:8787`。实体手机回环连接需另行验证。

| 故障测试变量 | 作用 |
| --- | --- |
| MT_MOCK_DELAY_MS | 3000 模拟慢响应，9000 超出客户端时限 |
| MT_MOCK_FAULT | `illegal` 返回越权动作，`stale` 回传错误版本，`decline` 明确拒绝 |

## 服务端接入

兼容 Chat Completions 接口的不同模型可在服务端切换。模型需能按提示输出 JSON 对象并返回非流式 usage。切换时同时调整服务地址、模型、计价和下列兼容参数，重新启动后在游戏内重新验证。客户端不能指定上游地址、模型或费率。

| 环境变量 | 设置 |
| --- | --- |
| MT_MODE | `cloud`。默认 `mock` 不访问供应商 |
| MT_CHAT_URL | 完整 HTTPS 端点，可使用兼容的 `/v1/chat/completions` 地址。不可附带密钥、查询串或用户信息 |
| MT_MODEL | 服务端授权的模型名称 |
| MT_PROVIDER_KEY | 仅由服务端进程读取的供应商密钥 |
| MT_OUTPUT_FIELD | 默认 `max_tokens`，也可用 `max_completion_tokens`，二者都限制为 240 |
| MT_JSON_OBJECT | 默认 `1` 传入 JSON 对象输出约束。兼容端点不支持此参数时填 `0`，仍会严格校验返回的 JSON |
| MT_THINKING | 可选 `enabled` 或 `disabled`，仅限认识 thinking.type 的端点。api.deepseek.com 默认 disabled，其他域名默认不传 |
| MT_INPUT_USD、MT_OUTPUT_USD | 每百万输入和输出 token 的美元数，按实际费率填写。若仅有示例费率，账本金额只能作为估算 |
| MT_CACHED_USD | 每百万命中缓存 token 的美元数，默认使用输入价 |
| MT_ACCOUNTS | 测试账户 JSON。每账户独立令牌，24 至 256 位可见 ASCII，不能与供应商密钥相同；不要用 sk- 开头 |
| MT_PROFILES | 可选。为同一兼容服务的不同模型提供独立价格。账户用 profile 引用其中一项 |
| MT_DB | SQLite 账本路径，默认 gateway/ledger.sqlite3。服务停止、升级、切换配置时保留此文件 |

账户 JSON 示例中，令牌是占位符。请在受控环境以 Python `secrets.token_urlsafe(32)` 等方式单独生成，保持账户名称固定，避免轮换令牌时重置配额。这里示例累计 20 次、0.05 美元估算额度。

```json
{"tester01":{"token":"<replace>","calls":20,"budget_micro_usd":50000}}
```

同一个 HTTPS 服务可以为不同玩家提供不同模型。已有的账户无需更改，仍用 MT_MODEL 和默认费率。以下为两项示例环境变量的值，替换占位的型号、价格和游戏令牌。配置的费率单位为美元每百万令牌，使用十进制字符串。新型号必须兼容当前端点和相同输出格式。配置错误时网关会拒绝启动。

`MT_PROFILES`

```json
{"light":{"model":"example/mini","input_usd":"0.3","output_usd":"1.2","cached_usd":"0.1"}}
```

`MT_ACCOUNTS`

```json
{"tester01":{"token":"<replace>","calls":20,"budget_micro_usd":50000,"profile":"light"}}
```

鉴权后选中的型号同时用于握手说明、上游请求、回执和账本。未单列缓存输入价时使用同型号的输入价。请以供应商实际账单为准。

## 验证模型影响游戏

离线检查在 Windows 工程目录中运行，需先导入 Godot 资源并安装上述 Python 虚拟环境。安装 OpenSSL 命令行可验证本地 TLS 握手，未安装时该项标注跳过。

```powershell
python tools/cloud20.py
python tools/cloud21_guard.py
```

离线检查覆盖本机 HTTPS 证书和令牌验证、供应商协议拦截测试、模型拒绝、其他人物同时行动、过期或目标变化后拒收，以及未组队的实际路线和读档。TLS 验证使用只在本次测试中受信任的临时证书，连接地址为 `127.0.0.1`。不修改手机、系统或正式游戏的证书信任。Mock 和拦截测试都不访问供应商。

`cloud21_guard.py` 还检查五人对话、动作与到场目标的二次校验、临场决定的接收与撤销、计价、节流、超时和重连。调度检查会跳过模拟请求间的实时时限，以加快回归。模拟对白和上游拦截只用于检查程序，不作为真实模型推理证据。

旧版单人测试保留 `python tools/cloud20.py --live` 入口。它仅供授权使用 `www.sub-coco.org` 与 `deepseek-v4.1-flash` 的测试者使用，可能产生费用。交互式终端隐藏输入或在父进程临时提供 `MT_PROVIDER_KEY`。单次运行会开启独立的本机临时网关，分配最多三次调用的新测试账户，示例费率按每百万输入 0.5 美元、输出每百万 2 美元估算。每次启动计数独立，实际总费用须由服务商限制。游戏进程仅收到短期测试令牌和本机网关地址。

自然场景从标题进入全新的普通世界，无组队、无指令，不清除敌人也不指定目的地。观察模型选中的人物、可选路线、行动步骤和回执。首个有效选择后断开测试连接以控制费用，之后按三倍时间推进游戏直到回驿或中断。检查实际位移、亲历、工具、经验、回程和重新读取的存档。若模型决定等待，独立检查 25 秒内是否仍然尊重该决定；这种结果不会计入完成冒险。

### 兼容旧版的夏芒场景

本机回归不产生账单。在 Godot 工程已导入、上述测试虚拟环境已准备好的前提下，执行以下命令。测试脚本会自己开启四个仅监听本机回环的临时 Mock 服务，覆盖握手、取消、过期、超时、位置变化、实际寻路、战斗伤害、物品入库和重载。

```powershell
$godot = '.\tmp\android\engine\Godot_v4.5.1-stable_win64_console.exe'
& $godot --headless --path game --script tests/network_test.gd
```

真实验证必须另行授权和启动 cloud 网关。仅给游戏测试进程提供 `MT_TEST_URL` 和 `MT_TEST_TOKEN`，分别为网关根地址与测试账户令牌。下列每条最多产生一次供应商请求，可能计费。不执行自动重试。

```powershell
& $godot --headless --path game --script tests/cloud_live.gd -- scout event
& $godot --headless --path game --script tests/cloud_live.gd -- gather chat
```

场景可选 scout 或 gather，触发可选 event 或 chat。脚本使用隔离存档，在铜管或山莓附近摆放队伍，清空敌人以隔离寻路和交互。模拟触发现场契机或玩家商量，等待时照常推进游戏。只有模型确实选择相应行动、服务端用量回执有效、夏芒完成移动并带回亲历记录、重新载入仍保留结果，才以 0 退出。Mock 握手、其他选择、迟到、拒绝或实际行为不达标均会以非 0 退出。不会替模型改选成功动作。

## 协议和用量

- 所有请求使用 `Authorization: Bearer <测试令牌>`。客户端验证 TLS 并禁止重定向。首次连接通过 `GET /v1/status` 与随机 24 位十六进制头 X-Mountain-Nonce，检查原样随机值、protocol=2、mode 和可用动作。本版另回传 model 与 journey 角色列表。旧网关未声明五人规划时，仅沿用夏芒同行协商。
- `POST /v1/plan` 限制 16 KiB，message 最长 512 字。客户端发送五项字符串标识 world_id、save_epoch、actor_id、request_id、plan_id，附 version、ttl 和 context。context 包括 protocol、trigger、perception、allowed、近期亲历与约定。
- 响应回显七项标识和条件，并给出 source、action 和 say。动作必须同时属于请求时和执行时的合法集合。暂停期间不执行，取消、离队、目标失效或换档后旧提议作废。
- 五人共用 trigger=journey 入口。握手里的 journey_kinds 列出支持的类型。kind=plan 代表选择行程，field 代表途中或同行时重新考虑，chat 代表玩家交谈。没有 kind 的旧版请求仍视为 plan。连接只支持第一种的老网关时，客户端会省略 kind，并禁用新增的云端用途。
- options 是游戏现场允许的行动和说明，allowed 在此基础上额外允许 decline。交谈必须同时提供 message 和 talk 选项。talk 只回应，保留当前计划。明确拒绝时可用 decline。模型只能选择一个键。答复到达后复核人物对应的版本和选项，包括同一动作是否更换对象。其他人物进度变化不会直接废掉这次选择。
- 同行协商使用 trigger=event 或 chat。允许 scout 勘察、gather 采集、cover 掩护、assist 操作绞盘、rescue 救援、follow 跟随、hold 守位、retreat 先行返驿和 decline 保持当前计划。勘察、采集和掩护还需匹配在场对象 ID。
- v2 云响应带 receipt，记录 request_id、模型、输入、输出、缓存、推理 token 与估算纳美元。来自供应商 usage 与服务端账本，模型文本不提供这些计量字段。客户端只在已通过 cloud 握手、收到有效回执、提议通过本地检查后显示真实云端。Mock 不返回云用量。
- 中文对白允许提问、数字和回忆。网关筛除明显伪造的交接、奖励与代码式内容。此类筛查不能理解所有自然语言，文本不直接写入事实或人物背包。
- 鉴权、并发、格式、预算、上游或账本异常、超时分别可返回 401、409、413/422、429、502/503、504。客户端等待约 7.5 秒，服务最长八秒。每人最多一个高层请求，同账户同一世界最多两个并发。五人共享一个自动请求通道，发起间隔至少 12 秒。手动商量优先，可能取消尚未执行的自动提议。已送达上游的请求即使取消也可能计费。夏芒同行期间拒绝提议后，32 秒游戏时间内抑制默认侦察，救援等即时应对照常执行。
- SQLite 按账户和请求 ID 防重，发送上游前预留次数与额度，成功收到 usage 后依据设置的单价结算。提议被拒时仍按实际用量结算。无 usage 的超时和异常保留原预留，需对照供应商账单。角色存档无法重置账本。费用按整数纳美元计算，推理 token 应包含在输出并按同价收费。预留输入取提示词 UTF-8 字节数加 512，输出限制 240。估算无法代替供应商账单与硬上限。
- 账本不保存正文或密钥。可在受控服务端用以下只读查询核对。charge 为空表示尚无有效用量回执。

```sql
SELECT account, request_id, created_utc, model, status, elapsed_ms, prompt,
       cached, completion, reasoning, reserve_nusd / 1e9 AS reserved_usd,
       charge_nusd / 1e9 AS estimated_usd
FROM calls ORDER BY rowid DESC LIMIT 30;
```

Phase 1.1 已通过授权网关接通真实模型。独立验证见[真实调用和游戏行动](../evidence/phase11/cloud-live.txt)及[供应商用量记录](../evidence/phase11/usage.json)。新安装默认离线，不附带服务器和账户凭据。

[网关自动回归](TEST_RESULTS.txt)中的供应商测试由 httpx.MockTransport 截获并提供固定响应，客户端网络回归仅连接本机 Mock。这些回归没有外部模型推理，与实际授权调用分开保存。
