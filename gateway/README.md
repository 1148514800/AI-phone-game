# 夏芒的提议网关

游戏可独立离线运行。配置连接后，玩家主动向夏芒提问，以及同行时首次触及撤退线，都可能发起提议请求。服务不运行战斗、存档或第二份世界。默认模式为 **Mock**，不会发起供应商请求。模型服务仅供有授权的封闭测试。

## 本机联调

以下命令从仓库根目录运行，使用 Python 3.11 以上版本。已在 Windows 的 Python 3.13.13 下测试。

```powershell
python -m venv tmp/gateway/.venv
$py = 'tmp/gateway/.venv/Scripts/python.exe'
& $py -m pip install -r gateway/requirements.txt
& $py -m unittest discover -s gateway -v
$env:MT_MODE = 'mock'
& $py -m uvicorn app:app --app-dir gateway --host 127.0.0.1 --port 8787 --workers 1
```

游戏里填根地址 `http://127.0.0.1:8787` 和 Mock 令牌 `mountain-local`，不要附加路径。与夏芒同行时试着说“跟我走”或“守住这里”。只有当前允许的行动才会通过校验。界面会标明模拟来源。按 Ctrl+C 停止网关。若使用已授权并开启 USB 调试的 Android 设备，可以在另一窗口执行 `adb reverse tcp:8787 tcp:8787`，测试结束后执行 `adb reverse --remove tcp:8787`。本项目尚未以真机确认此回环连接。

故障测试可在启动前设置以下环境变量。测试后删除相应变量并重启。

| 变量 | 取值与效果 |
|---|---|
| MT_MOCK_DELAY_MS | 3000 模拟慢响应，9000 超出游戏超时窗口 |
| MT_MOCK_FAULT | `illegal` 返回不在候选内的动作，`stale` 回传不匹配的版本 |

## 有授权后接入云模型

使用支持 Chat Completions、JSON 输出、非流式 usage、`max_tokens` 限制的服务。运行单个 Uvicorn 进程，由可信 HTTPS 入口转发到回环端口。仅在服务端设置下表中的环境变量。不要把供应商密钥放进游戏、源码、日志或测试令牌。

| 变量 | 配置方式 |
|---|---|
| MT_MODE | `cloud`，显式切换且必须提供以下必要参数 |
| MT_CHAT_URL | 完整 HTTPS 端点，例如 `https://api.deepseek.com/chat/completions` |
| MT_MODEL | 账户有权使用、符合上述接口的模型名 |
| MT_PROVIDER_KEY | 供应商 API 密钥 |
| MT_INPUT_USD、MT_OUTPUT_USD | 按账户价格填写每百万输入、输出 token 的美元数。按千分之一美元向上取整 |
| MT_CACHED_USD | 可选的缓存命中价，单位相同。缺省按输入价估算 |
| MT_ACCOUNTS | 测试账户 JSON，每个账户一个独立随机令牌，24–256 个可见 ASCII 字符。令牌不能和供应商密钥相同 |
| MT_DB | 可选 SQLite 文件路径。默认写入 gateway/ledger.sqlite3，备份并持久保留 |

账户结构示例中的令牌为无效占位符。可在服务端用 Python 的 `secrets.token_urlsafe(32)` 单独生成每个令牌。账户名保持稳定，轮换令牌时保留同一账户名。示例限制为累计 20 次且总额不超过 0.05 美元的**估算预算**。

```json
{"tester01":{"token":"<replace>","calls":20,"budget_micro_usd":50000}}
```

重新运行上节 Uvicorn 命令，将手机内地址换成网关的 HTTPS 根地址，令牌换成该玩家的测试令牌。游戏只向网关发送请求标识和精简上下文。网关只将上下文和角色提示词发给供应商，包括玩家手动输入、近期亲历记忆、目标、约定、角色状态和当前合法操作。不要在商量中输入敏感信息。

适配规则依据 [DeepSeek 的 Chat Completions 说明](https://api-docs.deepseek.com/api/create-chat-completion/) 与 [JSON 输出说明](https://api-docs.deepseek.com/guides/json_mode/)。此域名下显式关闭思考模式。其他兼容端点仅发送通用字段。仅支持推理 token 已包含在输出统计、且按相同价格计费的服务。

## 约束与账本

- 游戏请求 `POST /v1/plan`，使用 `Authorization: Bearer <令牌>`。请求上限 16 KiB，`context.message` 上限 512 字。输入包含五个字符串标识 `world_id/save_epoch/actor_id/request_id/plan_id`、非负整数版本 `version`、秒数 `ttl`（1–60）及 `context`。角色每次只能有一个在途请求，同账户同一世界最多两个。客户端还需在恢复、返回和实际行动前复核现场条件。
- 返回原样绑定七项标识及条件，另加 `source`（mock 或 cloud）、`action` 与 `say`。动作必须来自 `context.allowed`，限 `follow/hold/assist/rescue/retreat/decline`。忠实遵守当前约定和目击记录由游戏规则负责。建议仅以简短意向展示，网关对中文句式、长度和完成式措辞做筛查，文字筛查无法保证理解每种表达。建议不产生交接回执，也不作为事实写入游戏。
- 缺少授权返回 401，重复请求或并发超限返回 409，非法输入返回 413/422，预算不足返回 429，上游异常或非法建议返回 502，账本不可写返回 503，超时返回 504。服务最长等待八秒，无自动重试。客户端应保持当前安全计划，不因网关失败中断冒险。
- 账户按账户名和请求 ID 防重。发送上游前用 SQLite 写事务预留一次调用和估计成本，返回后依据实际用量与配置费率结算。文本非法但有合法用量时仍计费。没有用量回执的超时、中断和异常保留全额预留，需由服务端结合供应商账单核实，重启、游戏读档均不退回。Mock 的账面成本为零。账本只记录账户、请求 ID、模型、UTC 时间、用量、金额、状态和延迟，不存正文或密钥。
- 预留输入以提示词 UTF-8 字节数加 512 估计，输出上限 240 token。费用按整数纳美元记录，未计额外服务、汇率、非标准分词和隐性费用。网关估计无法代替供应商的账单或硬上限，请同时在供应商侧设置消费限制。
- 此版本响应玩家主动商量与撤退提醒。尚无后台人物批量队列、自动重试或自动对账。可在账本使用以下只读 SQL 核对调用。空的实计金额表示待核实，`reasoning` 已包含在 `completion` 内。

```sql
SELECT account, request_id, created_utc, model, status, elapsed_ms, prompt,
       cached, completion, reasoning, reserve_nusd / 1e9 AS reserved_usd,
       charge_nusd / 1e9 AS estimated_usd
FROM calls ORDER BY rowid DESC LIMIT 30;
```

## 验证范围

自动测试覆盖 11 项，包括真实本机 TCP 的 Uvicorn Mock、六种提议、参数校验、账户隔离、凭证轮换、重启防重、并发预留、费用结算、上游异常、非法输出和延时恢复。涉及供应商的单元测试使用 `httpx.MockTransport` 截获请求并注入固定响应，测试内的 cloud 字段不代表真实调用。没有向真实供应商发起推理请求，真实延迟、用量、费用、合规率和协作效果均未验证。
