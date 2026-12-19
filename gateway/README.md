# 夏芒的协商网关 · Phase 1.1

游戏默认离线。连接后，夏芒可根据现场处境主动决定调查、采集、掩护或协作，也可以回应玩家的商量。寻路、攻击命中、交接、存档和所有事实仍由游戏执行与校验。

## 在游戏中确认连接

在暂停页填写可信网关的 HTTPS 根地址与分配给你的测试令牌。令牌仅在本次运行中保留，不能使用供应商密钥。地址留空可断开。网关接收附近可调查地点、敌人与队伍状态、当前可选行动、近期亲历、约定和你输入的话。请勿输入隐私信息。

| 显示 | 含义 |
| --- | --- |
| 本地规则 | 未配置网关。夏芒仍会行动，明确的离线命令仍可执行 |
| 正在验证网关 | 正在检查地址、测试账户、协议版本和可用动作，无模型费用 |
| 模拟 Mock | 本机或测试服务器给出固定的模拟建议，不调用供应商 |
| 云端已配置 · 未调用 | 网关声明已配置供应商，尚未收到可核验的云提议 |
| 真实云端 | 这次连接已收到与实际请求 ID 匹配、附有效令牌用量的云端提议。信任边界是自管网关和它配置的供应商 |
| 规则 · 错误原因 | 令牌无效、额度耗尽或网络异常。网络异常后暂停主动请求 30 秒，手动商量可重试。鉴权失败或额度耗尽时请核查后重新配置 |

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
| MT_MOCK_FAULT | `illegal` 返回越权动作，`stale` 回传错误版本 |

## 服务端接入

使用有授权、支持 Chat Completions、JSON 对象输出、非流式 usage 和 max_tokens 限制的供应商。服务端配置后运行单个 Uvicorn 进程，供本机使用，或经可信 HTTPS 入口转发。不要把供应商密钥写进游戏、仓库、日志或测试令牌。

| 环境变量 | 设置 |
| --- | --- |
| MT_MODE | `cloud`。默认 `mock` 不访问供应商 |
| MT_CHAT_URL | 完整 HTTPS 端点，可使用兼容的 `/v1/chat/completions` 地址。不可附带密钥、查询串或用户信息 |
| MT_MODEL | 服务端授权的模型名称 |
| MT_PROVIDER_KEY | 仅由服务端进程读取的供应商密钥 |
| MT_THINKING | 可选 `enabled` 或 `disabled`，仅限认识 thinking.type 的端点。api.deepseek.com 默认 disabled，其他域名默认不传 |
| MT_INPUT_USD、MT_OUTPUT_USD | 每百万输入和输出 token 的美元数，按实际费率填写。若仅有示例费率，账本金额只能作为估算 |
| MT_CACHED_USD | 每百万命中缓存 token 的美元数，默认使用输入价 |
| MT_ACCOUNTS | 测试账户 JSON。每账户独立令牌，24 至 256 位可见 ASCII，不能与供应商密钥相同；不要用 sk- 开头 |
| MT_DB | SQLite 账本路径，默认 gateway/ledger.sqlite3。服务停止、升级、切换配置时保留此文件 |

账户 JSON 示例中，令牌是占位符。请在受控环境以 Python `secrets.token_urlsafe(32)` 等方式单独生成，保持账户名称固定，避免轮换令牌时重置配额。这里示例累计 20 次、0.05 美元估算额度。

```json
{"tester01":{"token":"<replace>","calls":20,"budget_micro_usd":50000}}
```

## 验证模型影响游戏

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

- 所有请求使用 `Authorization: Bearer <测试令牌>`。客户端验证 TLS 并禁止重定向。首次连接通过 `GET /v1/status` 与随机 24 位十六进制头 X-Mountain-Nonce，检查原样随机值、protocol=2、mode 和可用动作。
- `POST /v1/plan` 限制 16 KiB，message 最长 512 字。客户端发送五项字符串标识 world_id、save_epoch、actor_id、request_id、plan_id，附 version、ttl 和 context。context 包括 protocol、trigger、perception、allowed、近期亲历与约定。
- 响应回显七项标识和条件，并给出 source、action 和 say。可选行动包括 scout 勘察、gather 采集、cover 掩护、assist 操作绞盘、rescue 救援、follow 跟随、hold 守位、retreat 先行返驿和 decline 保持当前计划。动作必须同时属于请求时和执行时的合法集合。勘察、采集和掩护还需匹配在场对象 ID。暂停期间不执行，取消、离队、目标失效或换档后旧提议作废。
- v2 云响应带 receipt，记录 request_id、模型、输入、输出、缓存、推理 token 与估算纳美元。来自供应商 usage 与服务端账本，模型文本不提供这些计量字段。客户端只在已通过 cloud 握手、收到有效回执、提议通过本地检查后显示真实云端。Mock 不返回云用量。
- 中文对白允许提问、数字和回忆。网关筛除明显伪造的交接、奖励与代码式内容。此类筛查不能理解所有自然语言，文本不直接写入事实或人物背包。
- 鉴权、并发、格式、预算、上游或账本异常、超时分别可返回 401、409、413/422、429、502/503、504。客户端等待约 7.5 秒，服务最长八秒。每人最多一个高层请求，同账户同一世界最多两个并发。自动请求发起后或提议生效后至少 12 秒不会再次自动发起，手动商量不受该限频影响。夏芒主动选择维持计划时，八秒游戏时间内不给她重复布置任务。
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
