# 在 Android 上记住游戏网关

## 存储范围

配置属于本机上的「山外旅人 2」，两段旅程共用。保存对象仅包括网关的 HTTPS 根地址和游戏令牌。供应商密钥保留在网关，不能在手机端输入。存储层拒绝 sk- 前缀的令牌、网址中的认证信息、查询参数和远程 HTTP。唯一的明文协议例外是设备本机 127.0.0.1 端口 8787 的内置离线演示地址与固定模拟令牌配对，仅用于无计费测试。

[SecureLink.java](../tools/android_link/SecureLink.java) 使用 [Android Keystore](https://developer.android.com/privacy-and-security/keystore) 在当前应用的密钥空间中生成不可导出 AES 密钥，按 [KeyGenParameterSpec 的 GCM 用法](https://developer.android.com/reference/android/security/keystore/KeyGenParameterSpec) 限制为 AES-256-GCM。每次加密由加密服务生成新的 12 字节 IV，认证标签为 128 位。包名和版本化别名作为附加认证数据。地址与令牌一同加密，写入应用私有 noBackupFilesDir。使用 [AtomicFile](https://developer.android.com/reference/android/util/AtomicFile) 提交，并在成功返回前复读。读入损坏记录或密钥不可用时返回错误，不记录明文，也不使用内置密码替代。

[secure_link.gd](../game/secure_link.gd) 使用 Godot 4.5 的 [JavaClassWrapper 和 AndroidRuntime](https://docs.godotengine.org/en/4.5/tutorials/platform/android/javaclasswrapper_and_androidruntimeplugin.html) 接入。桌面版不保存令牌。游戏存档、服务器账本与本机登录信息分别维护。删除设备记录会移除关联密钥和密文，无法撤销服务器已发的游戏令牌。设备丢失时请同时从网关撤销令牌。

此功能支持自动恢复，因此不要求每次输入生物认证。设备是否具备硬件密钥隔离由 Android 系统决定。可用凭据在建立连接时会进入当前应用的运行内存，不能防御已控制系统或进程的对手。更换手机、卸载或清除数据后需要重新配置。

## 构建与验证

运行 `tools/build.ps1` 即可。构建使用现有 JDK 和 Android SDK，自行编译 D8 字节码，加入临时导出模板，再由引擎执行标准 APK 导出、签名和对齐。不会改写已安装的官方模板。构建脚本会检查 classes2.dex 包含预期类，且 APK 中存在已编译的 secure_link.gdc。直接用 Godot 默认模板导出时没有额外的 Java 类，功能将不可用。

项目内的 [独立检查脚本](../tools/android_link/probe.ps1) 在 tmp/link22 生成单独包名的测试 APK，使用合成测试值和不可解析的示例地址，不会发出模型或网关请求。给全新隔离的 Android 模拟器指定单独的 adb 端口后，从工程根目录运行。以下示例需要自行提供对应的专用模拟器。

```powershell
& .\tools\android_link\probe.ps1
python tools/android_link/check_probe.py 5062 emulator-5592
```

首次启动检查空记录、错误地址及令牌拒绝、HTTPS 测试数据写入。第二次冷启动检查恢复、替换、主动忘记。第三次冷启动检查无法恢复旧值。主游戏 APK 中没有这些探针脚本或测试值。
