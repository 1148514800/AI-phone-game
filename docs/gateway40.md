# 山外旅人 4.0 网关部署补充

Gateway.zip 内的 gateway 目录为本轮网关源码。gateway/README.md 保留了 3.1 起使用的 HTTPS 部署与 Android 配对流程，仍适用于 4.0。请一起更新服务端与客户端，使职业选择、协商动作和新的状态字段能够通过服务端校验。现阶段不附带公网地址或玩家令牌。

本次测试的上游为官方 DeepSeek。服务端设置 MT_CHAT_URL 为 `https://api.deepseek.com/chat/completions`、MT_MODEL 为 `deepseek-flash`、MT_THINKING 为 `disabled`、MT_REASONING_EFFORT 为 `low`。凭证仅通过服务器安全配置提供。务必按部署时的实际价格和预算配置费率、供应商额度及每个玩家的调用上限。客户手里只保留可撤销的游戏令牌。

安装好依赖后在解压目录执行 `python -m unittest gateway.check_phase40 -v`，本地验证新增协议。服务上线后按 gateway/README.md 的说明检查 HTTPS、证书、游戏令牌和账本，先以单个低额度账号做小范围验收。此前的本机 HTTPS 运行不能替代公网部署验证。
