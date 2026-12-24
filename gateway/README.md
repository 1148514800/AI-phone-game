# 山外旅人的规划网关 · Phase 5.4

5.4 正式线使用 HTTPS 云端服务，未连接时保留离线规则。九名核心人物通过同一个游戏网关接入。请先阅读[阶段目标协议](../docs/agent54.md)和[验证边界](../docs/models54.md)。旧版小模型资料只供查阅。

## 云端模式

使用独立 Python 环境安装 `gateway/requirements.txt`。按下文配置 `MT_MODE=cloud`、`MT_CHAT_URL`、`MT_MODEL`、三种费率、`MT_DB` 与 `MT_ACCOUNTS`。供应商凭证通过服务端进程密钥管理注入 `MT_PROVIDER_KEY`。不在客户端填写，不要放进示例配置、版本库、命令历史、日志或录屏。模型供应商与网关账户分别使用不同的密钥。不要将供应商地址直接填入游戏。

这次验收使用 `https://api.deepseek.com/chat/completions`、`deepseek-flash` 和独立的本机网关账户。供应商地址应指向聊天补全接口。模型、费率和账户预算都由管理员配置。更换模型或服务商前重新核对计费、JSON 模式及输出字段。使用受信任的 HTTPS 域名对手机提供服务，手机只接收网关网址与独立、限额、可撤销的游戏令牌。回环 HTTP 仅用于同机测试。仓库不提供在线账号。

状态响应中的 `goals54` 只在云端模式声明。服务器按人物当前可用的工具和指标检查 JSON，旧客户端仍可使用原协议。无效输出也会消耗预算。测试前用本地 Mock 及 `python -m unittest gateway.test_app` 检查接线，不需要调用付费服务。

游戏默认离线。连接后，石遥、弥朔、乌澈、夏芒和陶茵可以轮流请求模型选择路线、途中调整、向玩家提议或回答问题。人物会带上自己的目标、性格、物资、附近危险、同伴能力、关系与相关记忆。即使没和玩家组队也能主动发起。寻路、战斗、实际交易、发现归属和保存均在本地执行。

## 在游戏中确认连接

1. 从自己的网关管理员处私下取得一行连接码。格式为 `travellers.example.org:8443 <游戏令牌>`，中间有一个空格。示例域名和尖括号内容均需替换。只使用每位玩家单独签发的游戏令牌，不要输入供应商密钥、将令牌拼进网址或把连接码发到公开群组。
2. 在「暂停 → 伙伴连接」的单个遮罩框内粘贴整行。省略协议时会补上 HTTPS。核对框上显示的地址，确认可信。希望重启后自动恢复时，在验证前点选「记住连接」，再点「连接并验证」。初次默认仅本次可用。已经验证时也可勾选后点「重新连接」。
3. 连接验证不调用模型。看面板的模式与模型名。回到旅途后，自动规划和主动交谈都可能计费。可在公会选择人物传话，也可点路上出现的「回话」继续追问。游戏向配置的服务发送当前输入、人物处境、可用行动和相关记忆。追问最多附带当前人物最近四轮同来源交谈。原始输入不写入旅程存档，获采纳的人物回复可能被保存。不要输入隐私信息。

在支持安全存储的 Android 版本上，只有握手成功后才写入新记录。两段旅程共用这台设备的连接，切换旅程不会切换账户。桌面版或不支持安全存储的设备仅当次可用。设备保存失败时会提示，游戏仍可继续。更换连接前如需彻底移除旧令牌，先点「忘记已存连接」。仅取消勾选或新验证失败不会删除此前已保存的记录。

- 启动时自动核验已存连接。网关暂时不可用时在后台按 5、10、20、40、80、90 秒重试，之后每次间隔 90 秒。可以继续本地游戏。令牌无效时请向管理员换领连接码。
- 「本次离线」断开到下次启动。要永久断开，使用「忘记已存连接」并确认清除提示。设备遗失、连接码外泄时还要在服务器撤销令牌。
- 初始握手失败与进入游戏后的模型请求失败有不同处理。已连接后请求失败时参考下表。

| 显示 | 含义 |
| --- | --- |
| 本地规则 | 未配置网关。五名人物照常行动，明确的离线命令仍可执行 |
| 正在验证网关 | 正在检查地址、测试账户、协议版本和可用动作，无模型费用 |
| 模拟 Mock | 本机或测试服务器给出固定的模拟建议，不调用供应商 |
| 云端已配置 · 未调用 | 网关声明已配置供应商，尚未收到可核验的云提议 |
| 真实云端 | 这次连接已收到与实际请求 ID 匹配、附有效令牌用量的云端提议。信任边界是自管网关和它配置的供应商 |
| 模型限流 | 供应商暂时限流，两个通道都暂停发送 30 秒。排队消息取消，倒计时结束后可重新发送 |
| 规则 · 错误原因 | 网络中断后，自动请求按连续失败次数暂停 12、24、48 或 60 秒，手动商量可重试。鉴权失败或额度耗尽时请核查后重新配置 |

## 独立 HTTPS 网关

**本发行包交付可部署服务，未开通公共网关。** 完成部署后，手机只需能访问网关，不需要电脑常开或 USB 连接。

上线前需备齐以下条件。

- 一台授权使用且持续运行的服务器，具有固定可达的 HTTPS 端口、域名及 DNS 记录、手机信任的完整证书链及对应私钥。允许服务器通过 HTTPS 访问上游。
- 一个获授权的兼容模型端点、模型名、真实计价、供应商密钥与费用上限。为每位玩家生成独立的游戏令牌，配置累计次数、预算和长期保留的 SQLite 账本。下文「服务端接入」列明变量与示例。
- Python 3.11 或更新版本。解压后在包含 `gateway/` 的目录运行。服务管理器使用受限账户、固定工作目录、单进程并配置开机启动和异常重启。只通过服务管理器的受控环境注入密钥与账户配置。将 TLS 私钥、证书和账本存放在源码目录以外，限制读取权限，确保服务账户可写账本目录。不把密钥放进命令行、客户端或分发包。

### 用 systemd 保持服务运行

这套模板使用单个 Python 进程直接提供 HTTPS，适用于支持 `LoadCredential` 和 `%d` 的 Linux 主机。以下为新装步骤。升级时保留现有账户、令牌和账本，不要重新复制配置样例。迁移旧服务时先停服，备份并迁移 SQLite 账本，确认新服务能读写原账本再开放端口。

1. 将发行包里的 `gateway` 放在 `/srv/travellers/gateway`。代码和虚拟环境由管理员维护，服务账户只能读取。以管理员身份运行以下命令。

```sh
cd /srv/travellers
python3 -m venv venv
venv/bin/python -m pip install -r gateway/requirements.txt
install -d -m 0700 /etc/travellers
test -e /etc/travellers/cloud.json || install -m 0600 gateway/cloud.example.json /etc/travellers/cloud.json
install -m 0644 gateway/travellers.service /etc/systemd/system/travellers.service
```

2. 用私密编辑器填写 `/etc/travellers/cloud.json`。按下文费率表设置实际地址、型号、供应商密钥、价格字符串及每位玩家独立的随机令牌和两项上限。文件中的 `MT_ACCOUNTS`、可选的 `MT_PROFILES` 直接写 JSON 对象。模板预留 20 次和 0.05 美元，空值会阻止启动。将签发给该域名的完整证书链和无交互读取的私钥放在同目录的 `fullchain.pem`、`privkey.pem`，仅管理员可读。不要把这些文件放入发布包。
3. 启用服务，允许手机访问 TCP 8443，在可信终端执行最后一行并按提示输入游戏令牌。域名须替换为自己的域名。探测只发一次 `GET /v1/status`，使用系统信任的证书并禁止重定向，验证五人协议，不触发计费。它无法确认模型可用性或实际手机网络。

```sh
systemctl daemon-reload
systemctl enable --now travellers.service
systemctl is-active travellers.service
venv/bin/python -m gateway.probe_https https://travellers.example.org:8443
```

4. 向对应玩家私下提供一行 `域名:8443 游戏令牌`。只在可信设备与可信域名上使用。服务自动重启，账本位于 `/var/lib/travellers/ledger.sqlite3`。更新证书或轮换凭据后执行 `systemctl restart travellers.service`，再做探测。排查错误可用 `journalctl -u travellers.service -n 30`。停用时执行 `systemctl disable --now travellers.service` 并关闭入站端口。

### 手动启动或使用已有服务管理器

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

证书续期后重启服务。已有 HTTPS 反向代理时，也可以用 `python -m uvicorn gateway.app:app --host 127.0.0.1 --port 8787 --workers 1 --no-access-log` 作为内部入口。此入口使用环境变量，不读取 `MT_CLOUD_FILE`。代理对外只开放 TLS，保留 `Authorization` 和 `X-Mountain-Nonce`，不要重定向 API 请求，不记录请求正文和认证头。代理超时时间应长于网关的 11 秒上游时限。

**上线验收**

1. 按下表在服务进程中配置云端参数。检查启动无错误，确认域名、外网端口和证书链。使用独立的低额度验收账户，保持游戏暂停，粘贴连接码并验证。核对「云端已配置 · 未调用」和授权模型名。此操作不会消耗账本次数。
2. 在手机上关闭 Wi-Fi，使用移动网络再验证一次。开启「记住连接」并成功验证，彻底退出后重启，检查是否恢复相同的网关和模型。
3. 只有在已授权计费后才进入世界，向一名人物传话并观察回复、动作和来源。对照下文只读账本检查模型、用量和请求记录。无用量或超时时不要连续重试。
4. 更新服务器上的账户令牌后重启，确认旧令牌不再通过验证。重新发放连接码时沿用原账户名与账本。升级前备份账本。

随包的离线 HTTPS 检查仅覆盖本机回环和临时证书。没有公网域名、正式证书和实际部署环境时，不能据此宣称手机公网链路已通过。

## 本机测试

在仓库根目录运行以下 PowerShell 命令。使用 Python 3.11 以上，测试环境为 3.13。

```powershell
python -m venv tmp/gateway/.venv
$py = 'tmp/gateway/.venv/Scripts/python.exe'
& $py -m pip install -r gateway/requirements.txt
$env:MT_MODE = 'mock'
& $py -m unittest discover -s gateway -v
& $py -m unittest gateway.check_phase20 gateway.check_phase21 gateway.check_phase23 gateway.check_phase231 -v
& $py -m uvicorn app:app --app-dir gateway --host 127.0.0.1 --port 8787 --workers 1
```

在桌面游戏点「本机模拟」填入回环地址和固定模拟令牌，再点「连接并验证」。此按钮只填值，不会自行启动服务。面板内唯一允许的 HTTP 地址与令牌组合是 `http://127.0.0.1:8787 mountain-local`。在公会选择人物试着询问「你准备去哪儿」，再点「回话」追问。Mock 只用于检查连接和流程。按 Ctrl+C 停止服务。

已授权 USB 调试的测试手机可通过 `adb reverse tcp:8787 tcp:8787` 使用回环地址，测试完执行 `adb reverse --remove tcp:8787`。实体手机回环连接需另行验证。

| 故障测试变量 | 作用 |
| --- | --- |
| MT_MOCK_DELAY_MS | 3000 模拟慢响应，9000 超出客户端时限 |
| MT_MOCK_FAULT | `illegal` 返回越权动作，`stale` 回传错误版本，`decline` 明确拒绝 |

## 服务端接入

兼容 Chat Completions 接口的不同模型可在服务端切换。模型需能按提示输出 JSON 对象并返回非流式 usage。切换时同时调整服务地址、模型、计价和下列兼容参数，重新启动后在游戏内重新验证。客户端不能指定上游地址、模型或费率。

使用 DeepSeek 官方端点时，在服务端的 `cloud.json` 中设置以下四项。其余必填项沿用模板，按实际账户填写凭据和价格。

```json
{
  "MT_CHAT_URL": "https://api.deepseek.com/chat/completions",
  "MT_MODEL": "deepseek-flash",
  "MT_THINKING": "disabled",
  "MT_REASONING_EFFORT": "low"
}
```

在 `api.deepseek.com` 上，后两项也是网关默认值。网关会在同一个请求中传入 `"thinking":{"type":"disabled"}` 和 `"reasoning_effort":"low"`。这说明网关发出了哪些参数。供应商是否接受该型号、如何处理推理设置，需结合实际响应与用量核对。握手、账本和回执中的型号均取自服务端请求配置，供应商可能回传不同的型号名。

| 环境变量 | 设置 |
| --- | --- |
| MT_MODE | `cloud`。默认 `mock` 不访问供应商 |
| MT_CHAT_URL | 完整 HTTPS 端点，可使用兼容的 `/v1/chat/completions` 地址。不可附带密钥、查询串或用户信息 |
| MT_MODEL | 服务端授权的模型名称 |
| MT_PROVIDER_KEY | 仅由服务端进程读取的供应商密钥 |
| MT_OUTPUT_FIELD | 默认 `max_tokens`，也可用 `max_completion_tokens`，二者都限制为 240 |
| MT_JSON_OBJECT | 默认 `1` 传入 JSON 对象输出约束。兼容端点不支持此参数时填 `0`，仍会严格校验返回的 JSON |
| MT_REASONING_EFFORT | 可选 `none`、`minimal` 或 `low`。在 api.deepseek.com 上关闭思考时默认传 `low`。其他域名默认不传，显式设置后仅发送该参数，省略 thinking.type |
| MT_THINKING | 可选 `enabled` 或 `disabled`，仅限认识 thinking.type 的端点。api.deepseek.com 默认 disabled，其他域名默认不传 |
| MT_INPUT_USD、MT_OUTPUT_USD | 每百万输入和输出 token 的美元数，按实际费率填写。若仅有示例费率，账本金额只能作为估算 |
| MT_CACHED_USD | 每百万命中缓存 token 的美元数，默认使用输入价 |
| MT_ACCOUNTS | 测试账户 JSON。每账户独立令牌，24 至 256 位可见 ASCII，不能与供应商密钥相同。不要用 sk- 开头 |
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

以下游戏侧脚本需使用完整源码包。离线检查在 Windows 工程目录中运行，需先导入 Godot 资源并安装上述 Python 虚拟环境。安装 OpenSSL 命令行可验证本地 TLS 握手，未安装时该项标注跳过。

```powershell
python tools/cloud20.py
python tools/cloud21_guard.py
```

离线检查覆盖本机 HTTPS 证书和令牌验证、供应商协议拦截测试、模型拒绝、其他人物同时行动、过期或目标变化后拒收，以及未组队的实际路线和读档。TLS 验证使用只在本次测试中受信任的临时证书，连接地址为 `127.0.0.1`。不修改手机、系统或正式游戏的证书信任。Mock 和拦截测试都不访问供应商。

`cloud21_guard.py` 还检查五人对话、动作与到场目标的二次校验、临场决定的接收与撤销、计价、节流、超时和重连。调度检查会跳过模拟请求间的实时时限，以加快回归。模拟对白和上游拦截只用于检查程序，不作为真实模型推理证据。

完整源码包中，旧版单人测试保留 `python tools/cloud20.py --live` 入口。它仅供授权使用 `www.sub-coco.org` 与 `deepseek-v4.1-flash` 的测试者使用，可能产生费用。交互式终端隐藏输入或在父进程临时提供 `MT_PROVIDER_KEY`。单次运行会开启独立的本机临时网关，分配最多三次调用的新测试账户，示例费率按每百万输入 0.5 美元、输出每百万 2 美元估算。每次启动计数独立，实际总费用须由服务商限制。游戏进程仅收到短期测试令牌和本机网关地址。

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
- 响应回显七项标识和条件，并给出 source、action 和 say。动作必须同时属于请求时和执行时的合法集合。执行前要校验请求、人物和现场，失效的提议作废。
- 五人共用 trigger=journey 入口。握手里的 journey_kinds 列出支持的类型。kind=plan 代表选择行程，field 代表途中或同行时重新考虑，chat 代表玩家交谈。没有 kind 的旧版请求仍视为 plan。连接只支持第一种的老网关时，客户端会省略 kind，并禁用新增的云端用途。
- options 是游戏现场允许的行动和说明，allowed 在此基础上额外允许 decline。交谈必须同时提供 message 和 talk 选项。talk 只回应，保留当前计划。明确拒绝时可用 decline。模型只能选择一个键。答复到达后复核人物对应的版本和选项，包括同一动作是否更换对象。其他人物进度变化不会直接废掉这次选择。
- 同行协商使用 trigger=event 或 chat。允许 scout 勘察、gather 采集、cover 掩护、assist 操作绞盘、rescue 救援、follow 跟随、hold 守位、retreat 先行返驿和 decline 保持当前计划。勘察、采集和掩护还需匹配在场对象 ID。
- v2 云响应带 receipt，记录 request_id、模型、输入、输出、缓存、推理 token 与估算纳美元。来自供应商 usage 与服务端账本，模型文本不提供这些计量字段。客户端只在已通过 cloud 握手、收到有效回执、提议通过本地检查后显示真实云端。Mock 不返回云用量。
- 中文对白允许提问、数字和回忆。网关筛除明显伪造的交接、奖励与代码式内容。此类筛查不能理解所有自然语言，文本不直接写入事实或人物背包。
- 云端现场判断的有效期为 6 秒，夏芒旧入口为 8 秒，五人出发和交谈为 9 秒。网关从收到请求起分别给上游最多 4、6、7 秒，客户端从发出起分别等 5.5、7.5、8.5 秒，剩下半秒用于主循环校验。客户端按实际经过的时间计时。旧版五人请求 ttl=13 和 ttl=10 的网关上限仍为 11 秒和 8 秒。模拟请求最多 8 秒。网关将可复用连接保留 30 秒。
- 网关精简空字段和标准邀约中重复的说明，保留目标、记忆、对话、全部合法选项和额外条件。`status.traveller.task` 表示旅人的委托，人物可以参考它判断是否同路。出现 `invite_路线` 或 `meet_up` 选项时，模型可决定邀约、独行或拒绝。实际组队仍需玩家同意。
- 远行路线沿用游戏提供的选项。比如 `east_pump` 表示去风轮泵，`invite_east_pump` 表示当面邀请旅人同行。`status.journey` 可带远行动机或过往经历，`status.destination` 标明本次远行目的地。目的地、当前路段或伙伴改变后，旧的行动提议作废。
- 每人最多一个高层请求，同账户同一世界最多两个并发。优先调度待发对话。两位人物可并行，同一人物保持先后顺序。自动提议每滚动 60 秒最多五次，手动消息也计入服务端限额。已送达上游的请求即使取消也可能计费。五人规划明确拒绝后保留 35 秒游戏时间，旧夏芒协商入口保留 32 秒。救援等即时应对照常执行。
- SQLite 按账户和请求 ID 防重，发送上游前预留次数与额度，成功收到 usage 后依据设置的单价结算。提议被拒时仍按实际用量结算。无 usage 的超时和异常保留原预留，需对照供应商账单。角色存档无法重置账本。费用按整数纳美元计算，推理 token 应包含在输出并按同价收费。预留输入取提示词 UTF-8 字节数加 512，输出限制 240。估算无法代替供应商账单与硬上限。
- 账本不保存正文或密钥。可在受控服务端用以下只读查询核对。charge 为空表示尚无有效用量回执。

```sql
SELECT account, request_id, created_utc, model, status, elapsed_ms, prompt,
       cached, completion, reasoning, reserve_nusd / 1e9 AS reserved_usd,
       charge_nusd / 1e9 AS estimated_usd
FROM calls ORDER BY rowid DESC LIMIT 30;
```

## 失败排查

网关错误响应保留原有 `detail`，另带固定值 `code`。网关的失败日志只输出状态、代码和耗时。客户端应只识别白名单代码，不显示任意服务端文本。成功响应不增加字段。单次请求不会自动重试。

| HTTP | code | 含义 |
| --- | --- | --- |
| 401 / 429 | `auth` / `quota` | 游戏令牌或账户配额问题 |
| 409 | `busy`、`duplicate` | 角色或世界忙，或请求重复 |
| 413 / 422 | `too_large` / `bad_request` | 超出大小限制或协议校验失败 |
| 503 / 504 | `ledger` / `expired`、`upstream_timeout` | 账本不可用、发出前已过期或上游超时 |
| 502 | `upstream_auth`、`upstream_rate`、`upstream_http`、`upstream_network` | 上游凭据、限流、其他 HTTP 错误或传输失败 |
| 502 | `bad_response`、`bad_usage` | 上游响应无法解析或用量缺失、异常 |
| 502 | `model_truncated`、`model_format`、`model_action`、`model_text` | 输出截断、格式有误、行动越界或对白未通过校验 |

服务端回归测试使用 httpx.MockTransport 模拟供应商响应。它们不产生真实推理费用。每轮真实模型证据与客户端游戏测试记录在完整源码包的 `evidence/` 下独立保存。

## 3.1 传习与人物记忆

五名人物的计划选项可包括查找法书、邀人共读、拜师、研究、买入或更换装备。游戏根据人物当前位置、经历、已知法术和可用物资生成选项。网关只提议行动。走到书页、扣款、学习、穿戴和熟练度仍由游戏执行。角色的个人库存、当前同伴、过往关系、经历来源和法术进度分开表达，重要状态变化时游戏会拒收过期提议。自由对白仍可能说错，玩家应以实际状态为准。

在完整工程根目录可用虚拟环境的 Python 运行 `python -m unittest gateway.check_phase31 -v` 离线核验新版协议。付费实测另行隔离，详见 Phase 3.1 工程报告。
