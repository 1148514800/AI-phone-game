# Phase 5.8 Linux 网关离线复验

提交 `8c61e45973f29763ea2f30eee901047fb1b7de9f` 在隔离 Linux 客体中单轮通过全部 **69 项**，没有跳过。权限专项先单独执行，三项均包含在全套内。原有独立 HTTPS 监听测试也在原超时条件下通过。

| 范围 | 结果 | 测试耗时 |
| --- | --- | --- |
| 私有配对、所有者文件、凭据读取 | 3/3 | 1.083 秒 |
| 网关全套 | 69/69 | 23.554 秒 |

[串口完整记录](linux.txt)保留了预期的错误响应、测试结果、启动诊断和关机状态，仅统一行尾、删除空行、行尾空格和终端色码。[复验清单](linux.json)记录归档版本、镜像、输出摘要及运行参数。运行于北京时间 2026-12-27 16:14:33 至 16:15:42，包含启动和关机，共 69.062 秒。

## 隔离范围

复用 [5.7.5 的已校验镜像](../../phase575/net/linux.json)，从 Git 归档逐个取出其中 24 个项目文件，包含两个历史输入。与原镜像相比只有 `gateway/app.py` 内容变化。客体内另核对七个网关文件的 SHA-256。未修改用例、网关、文件权限规则或等待时间。

QEMU 后台无界面运行，使用 2 个虚拟 CPU、640 MiB 内存。宿主进程使用低于正常的优先级，核实亲和掩码为 `0xff00`，限于性能核对应的逻辑处理器 8–15。客体无外部网卡和宿主共享目录，只启用客体内回环。测试以 UID 1000 运行，临时目录模式为 0700，使用模拟响应及临时测试材料。未读取真实服务凭据、访问外部模型或更改宿主网络设置。结果只覆盖本次 Linux 环境。

## 复现

在 Linux 的独立归档副本中使用非特权账户、支持 POSIX 权限的临时目录和仅回环网络。实测使用 Alpine x86_64、Python 3.12.16、OpenSSL 3.5.10 及网关依赖。保留 `gateway`、`evidence/phase53/inputs.json` 和 `evidence/phase54/inputs.json`，在归档根目录执行以下命令。

```sh
export MT_MODE=mock
python3 -B -m unittest -v gateway.test_rc57.RCTests.test_private_pair gateway.test_rc571.RC571.test_owner_files gateway.test_rc571.RC571.test_owner_credential_loading
python3 -B -m unittest -v gateway.test_app gateway.test_rc57 gateway.test_rc571 gateway.test_usb56 gateway.check_phase40 gateway.check_phase32 gateway.check_phase31 gateway.check_phase231 gateway.check_phase23 gateway.check_phase21 gateway.check_phase20
```

原 Windows 机器可使用[复验脚本](reproduce.py)。它需要已有的 `%TEMP%\MT573\posix` 模拟器、内核和 `%TEMP%\posix575-*\gateway575.cpio`，校验三者摘要与性能核布局后才启动。脚本会写入同目录的日志和清单，建议在独立检出中运行。

```powershell
$dir = (Resolve-Path 'evidence/phase58/linux').Path
$run = Start-Process -WindowStyle Hidden -FilePath (Get-Command python.exe).Source -ArgumentList '-B','reproduce.py' -WorkingDirectory $dir -Wait -PassThru
$run.ExitCode
```
