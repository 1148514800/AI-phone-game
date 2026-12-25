# Android 云端连接与私有部署

默认离线也可以玩。安装包没有内置公网地址或供应商密钥。以下步骤针对已有授权的 Linux 主机、域名、证书和模型账户。此次没有买服务器、注册域名、开放端口或将服务部署到公网。

## 服务端准备

沿用单实例 [HTTPS 服务](../gateway/serve_https.py) 和 [systemd 配置](../gateway/travellers.service)。准备 Python 3.12、支持 LoadCredential 的 systemd、指向主机的域名和手机系统信任的完整证书链。下例假定在项目根目录以管理员身份配置。先仅允许已授权测试网络访问服务端口。证书文件由服务器管理员提供。

```sh
install -d -m 0755 /srv/travellers/gateway
install -d -m 0700 /etc/travellers
cp gateway/*.py gateway/people.json gateway/requirements.txt /srv/travellers/gateway/
python3.12 -m venv /srv/travellers/venv
/srv/travellers/venv/bin/python -m pip install -r gateway/requirements.txt
install -m 0600 /path/to/fullchain.pem /etc/travellers/fullchain.pem
install -m 0600 /path/to/privkey.pem /etc/travellers/privkey.pem
install -m 0644 gateway/travellers.service /etc/systemd/system/travellers.service
```

在服务器私密终端生成独立的游戏令牌。示例只创建首次配置，已有文件时会停止。示例给一位测试者分配 20 次调用，账本预算上限 0.05 美元。价格字段按每百万 token 的美元费用填写，应先核对账户报价，尤其是缓存价格。模型供应商扣款以其账单为准。

```sh
umask 077
/srv/travellers/venv/bin/python - <<'PY'
import getpass, json, secrets
from pathlib import Path
token = secrets.token_urlsafe(32)
cfg = dict(MT_CHAT_URL="https://api.deepseek.com/chat/completions",
           MT_MODEL="deepseek-flash",
           MT_PROVIDER_KEY=getpass.getpass("Provider secret: "),
           MT_INPUT_USD=getpass.getpass("Input USD per million: "),
           MT_CACHED_USD=getpass.getpass("Cached USD per million: "),
           MT_OUTPUT_USD=getpass.getpass("Output USD per million: "),
           MT_ACCOUNTS={"tester01":dict(token=token, calls=20, budget_micro_usd=50000)})
with Path("/etc/travellers/cloud.json").open("x") as f:
    json.dump(cfg, f)
PY
systemctl daemon-reload
systemctl enable --now travellers.service
systemctl is-active travellers.service
```

示例服务监听 8443。凭据和 TLS 私钥只由服务端读取。数据库在 `/var/lib/travellers/ledger.sqlite3`，保持单 worker。每个账号单独生成令牌，通过私密渠道只传递域名和对应游戏令牌。配置文件包含供应商凭据，不能整份发给玩家。需换模型时，服务端可按 [账号配置](../gateway/README.md) 绑定 MT_PROFILES 中的型号与费率，或整体调整 MT_CHAT_URL、MT_MODEL、费率和鉴权配置。证书续签、令牌撤销或模型配置变更后重启服务。更换同一账号的令牌时保留账号名与账本。

## 验证与配对

1. 在已信任证书的管理端执行下行命令，把示例域名换成真实域名。按提示输入该玩家的游戏令牌。脚本仅调用 GET /v1/status，校验证书、随机值、协议、九人注册表、规划能力和额度字段。验证不会调用模型。

   ```sh
   cd /srv/travellers
   venv/bin/python -m gateway.probe_https https://your-host.example:8443
   ```

2. 手机上从「暂停 → 伙伴连接」粘贴一行 `your-host.example:8443 游戏令牌`。核对目标域名后选择「连接并验证」。也可带 https:// 前缀。手机端禁止把供应商密钥当作游戏令牌。令牌不放 URL 参数。支持安全存储时可选「记住连接」，否则仅在本次运行持有。清除时用「忘记已存连接」。
3. 核对连接页显示的型号、人数、验证时剩余次数与预算。额度为握手时快照。服务端对每次请求重新计算余额。经付费授权后再从公会「传话」发一条问题，查验来源为云端并核对服务端的计费回执。显示「已配置」只表示握手通过。显示 Mock 的测试服务没有任何真实推理能力。
4. 断线时本地规则继续运行，临时故障的重连间隔从 5 秒退避到最多 90 秒。也可以手动重新连接。凭据错误需要重新配对。遇到额度不足应检查调用次数、预算和未结预留，保留数据库。连接测试不会绕过鉴权或恢复额度。

## 验收覆盖

- 桌面游戏通过本机环回网关连接真实 DeepSeek，HTTPS 由网关与供应商之间使用。
- [网关回归](../evidence/phase55/gateway.txt)启动本机临时 TLS 监听，用测试证书验证受信任连接成功、错误信任链与错误令牌被拒、握手不记费。账号隔离和预算以模拟供应商验证。
- Android 模拟器用仅限本地的 8787 端口转发通过 [Mock 验证](../evidence/phase55/phone-mock.txt)，包括握手和两次计划请求。测试后删除映射。此路径仅用于开发测试。
- 未获得可对外开放的主机及域名授权，尚未验证实体手机经公网证书访问真实模型、长时移动网络切换或证书自动续签。
