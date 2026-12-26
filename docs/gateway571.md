# 5.7.1 · 手机独立连接与网关运维

## 当前能用什么

APK 可离线玩。没有常驻公网入口，尚无可用于手机独立上网的连接码。检查了可用的部署账号、SSH 主机别名、云平台工具和部署环境，未发现可获授权复用的常驻主机、域名控制权及公网证书。没有购买、注册、开通公网隧道或公开托管。已验证的开发机私网服务在试验结束时关闭，测试码已失效。

最少需要一台获准常驻并持久保存 SQLite 的 Linux 主机、指向它的可控子域名、手机系统信任的 TLS 完整证书链和密钥、获准入站的 TCP 8443 及出站 HTTPS、可用的 DeepSeek 额度。复用现有资源即可。还要有服务维护和公网暴露授权。经手过聊天的供应商凭据建议先轮换，新的凭据只在服务器私密终端输入。

已在开发机仓库外生成独立的 **traveller571** 账户文件（文件 0600，目录 0700），没有厂商密钥。首次开通上限 40 次、0.025 美元，两项任一先到或不足以预留下一次请求即停止。这是累计限制，未自动续期。实测用了另外的账号。该文件仅供管理员，不能直接粘贴到游戏。

## 管理员首次部署

准备 Python 3.12、支持 LoadCredential 的 systemd、可续签的域名证书。以下以管理员在服务器上的项目根目录操作。将证书示例路径替换为实际文件。先让端口只接受测试来源。已有部署应先保存配置和数据库，不要覆盖原凭据。

```sh
install -d -m 0755 /srv/travellers/gateway
install -d -m 0700 /etc/travellers
install -m 0644 gateway/*.py gateway/people.json gateway/requirements.txt /srv/travellers/gateway/
python3.12 -m venv /srv/travellers/venv
/srv/travellers/venv/bin/python -m pip install -r gateway/requirements.txt
install -m 0600 /path/to/fullchain.pem /etc/travellers/fullchain.pem
install -m 0600 /path/to/privkey.pem /etc/travellers/privkey.pem
install -m 0644 gateway/travellers.service /etc/systemd/system/travellers.service
```

通过核实主机指纹的加密通道传输私有 owner.json，使用 root 所有、0600 权限放在 /etc/travellers/owner.json。只在全新独立环境且没有已分配账号时，才用 `venv/bin/python -m gateway.owner571 create /etc/travellers/owner.json` 生成。工具在 /srv/travellers 下运行，拒绝覆盖现有文件。

```sh
cd /srv/travellers
umask 077
venv/bin/python -m gateway.owner571 configure /etc/travellers/owner.json --out /etc/travellers/cloud.json
systemctl daemon-reload
systemctl enable --now travellers.service
systemctl is-active travellers.service
journalctl -u travellers.service -n 20 --no-pager
```

在持有相同 owner.json 的受信管理端从外网检查。示例在源码目录运行，依赖同 gateway/requirements.txt，换成自己的真实域名。先确认运营者与域名可信。HTTPS 校验无法识别由攻击者自己持证的其他域名。

```sh
umask 077
python3 -m gateway.owner571 pair "$HOME/.travellers571/owner.json" \
  --url https://your-host.example:8443 --out "$HOME/.travellers571/pair"
```

[签发程序](../gateway/owner571.py)先用[免费探测](../gateway/probe_https.py)校验证书、认证、随机挑战、协议、能力和正额度，不跟随跳转。验证通过才生成 0600 文件。只把 pair 内的一行通过受信私密通道交给对应玩家。禁止公开粘贴、录屏、提交配置或发送 cloud.json。连接码是可重复使用的游戏令牌，泄露时应保留账号名及账本，替换双方持有的游戏令牌及对应服务配置，再重启服务并重新配对。

## 上线检查与恢复

- 按[手机指南](quick571.md)配对，勾「记住连接」。支持的 Android 设备用 Keystore 和 AES-GCM 将域名和令牌一起保存在不参与备份的私有目录。重启要重新验证。解锁失败时忘记并配对。连接码不会填回可编辑框。
- 先用外部 Wi-Fi 再用蜂窝网络，断开 USB，关闭开发机。核实模型名、可用次数、预算，传话并验证行动落地。重启手机进程、重启服务、模拟断网重连后核对请求号、账本与余量。手机换网后若有在途请求会等其完成或超时，失败后退避 5 至 90 秒，仅重验连接，不重发上次行动。点「重新连接」可刷新其他设备消耗后的额度。
- 服务只启动一个 worker。每账号跨世界最多两条在途，同世界同人物一条。60 秒内最多 24 次已认证的规划接口尝试，重启清除内存频率窗口。调用次数、预算预留和请求号唯一约束持久化。服务进程总并发 32，仍需主机入口限流。不要在反向代理上记录认证头、请求体、响应体或自动重试 POST。
- [服务单元](../gateway/travellers.service)失败后 10 秒重启，300 秒内最多启动 6 次。查看 journal，仅记录状态、错误分类与耗时，单位日志限速每分钟 60 条。配置系统日志轮转和磁盘上限。达到重启上限时检查凭据权限、证书、端口和磁盘，修复后运行 `systemctl reset-failed travellers.service` 再启动。续签时同步更新证书和私钥，重启并重做外网验证。
- 备份 /var/lib/travellers/ledger.sqlite3 时使用 SQLite 在线备份或停服复制，保护备份，恢复后做 `PRAGMA integrity_check` 和逐账号对账。不得重置账本或换账号名绕过预算。进程在上游已接收而回执未持久化时崩溃，未决预留继续占用额度。同一个请求号不会重发，无法仅凭本地记录确认供应商是否已收费。先核对上游明细再处理。
- 握手成功表示网关身份与能力已验证，供应商可用性要通过实际调用确认。独立公网、真实运营商切换、证书续签、生产主机开机自启与崩溃拉起均待部署后实测。本轮实测边界见[验收报告](phase571-report.md)。
