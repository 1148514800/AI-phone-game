# Android 构建与安装

## macOS 本次构建

本次交付使用 Apple Silicon、Godot 4.5.1 stable 原版 Release 模板、JDK 17 和 Android SDK 35。运行 `python3 tools/build_mac.py`。脚本使用本地工具链，未包含自动下载步骤。全新环境需在仓库的 `tmp/android/` 下放置以下文件或目录，并在 Godot Android 导出设置中指定本机 JDK 和 SDK。

- `engine/Godot.app` 和 `engine/editor_data/export_templates/4.5.1.stable/android_release.apk`
- `jdk/Contents/Home`、`sdk/platforms/android-35`、`sdk/build-tools/35.0.0` 和 `sdk/platform-tools`
- 内部测试签名 `debug.keystore`，使用 Android 默认开发别名。签名文件不随源码分发。若需在手机上保留已有进度，请用相同签名覆盖安装，切勿先卸载。

脚本在临时副本中加入连接桥，导入、导出、校验后写入 `dist/Phase5.7.1/MountainTraveler-Phase5.7.1.apk`。通过 `adb -s SERIAL install -r dist/Phase5.7.1/MountainTraveler-Phase5.7.1.apk` 安装。macOS 产物未启用下文 Windows 旧 x86_64 模拟器专用处理。

## Windows 构建

在 Windows x64 的 PowerShell 中，从仓库根目录执行。如已有 Windows 工具链，运行下列命令。

```powershell
& .\tools\build.ps1
```

从源码压缩包或全新工作区开始时，先查阅 [Godot 4.5 Android 导出说明](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_android.html) 和 [Android SDK 使用条款](https://developer.android.com/studio#downloads)，确认具备使用相应工具的许可。首次构建需联网下载约 1.76 GB，预留 5 GB 空间。需要 PowerShell 5.1 或更新版、Python 3.11 以上和 `curl.exe`。

```powershell
& .\tools\build.ps1 -Prepare
```

`-Prepare` 使用固定版本和摘要校验下载归档，在独立目录内创建编辑器配置。后续构建可离线执行。工具链目录变动时，编辑器设置中的 SDK 路径也需要更新。在新位置可用空目录配合 `-ToolRoot` 和 `-Prepare` 重新创建。合适的目录名示例为 `D:\SnowGardenTools`。

| 组件 | 版本与用途 |
| --- | --- |
| [Godot](https://godotengine.org/download/archive/4.5.1-stable/) | 4.5.1 stable f62fdbde1 Windows x64 和同版 Android Release 模板 |
| [Temurin](https://github.com/adoptium/temurin17-binaries/releases/tag/jdk-17.0.21.1%2B2) | OpenJDK 17.0.21.1+2 |
| [Android SDK](https://developer.android.com/tools/releases/platform-tools) | Platform 35 r2，Build Tools 35.0.0，Platform Tools 37.0.4 |

本工程使用官方预编译模板，导出过程不编译原生库。构建脚本还会将 [安全连接桥](link22.md) 编译成 classes2.dex 加入临时模板，验证 APK 已包含桥和调用脚本。脚本运行资源导入、Release 导出、`apksigner verify`、`zipalign -c -P 16 4` 和 `aapt` 清单检查，最后将签名产物写入 `dist/Phase5.7.1/MountainTraveler-Phase5.7.1.apk` 并打印 SHA-256。导出包括授权文本，排除 `game/tests`。使用本地开发签名，仅供内部试玩。与 0.2.0 至 0.5.7 保持同一包名，仅原签名一致时可覆盖安装。与 0.1.1 共存。后续若希望覆盖本独立试玩包并保留存档，请留存原始 `tmp/android/debug.keystore`，避免将密钥放进源码包。其他机器新生成的开发签名不能直接覆盖原版本。

### x86_64 模拟器的兼容设置

Windows 默认脚本调用 [compat.py](../tools/compat.py) 在隔离目录创建工程副本和专用模板。原版 Godot 的两个 ARM 引擎库原样保留。此游戏不使用自定义全局着色器变量或动态光源。旧模拟器驱动无法链接原始画布着色器。仅对 x86_64 使用较小的内嵌 GLSL 数组声明，全局项 16 个，二维光照 8 个。脚本按原始库 SHA-256、字符串数量及等长条件校验。具体声明和来源可核查 [Godot 的 GLES3 画布实现](https://github.com/godotengine/godot/blob/4.5.1-stable/drivers/gles3/rasterizer_canvas_gles3.cpp) 和 [画布 uniform 声明](https://github.com/godotengine/godot/blob/4.5.1-stable/drivers/gles3/shaders/canvas_uniforms_inc.glsl)。

另在导出副本中调低全局变量及三维灯光上限。主场景仅在 Android x86_64 启用直接绘制和 Y 轴补偿。ARM 手机走引擎的常规呈现流程。若使用新引擎、引入动态灯光或全局着色器变量，需要重新验证这些界限。构建参数 `-Stock` 供诊断时跳过临时模板和副本，无法在老款 SwiftShader 上保证正常显示。

## 安装与验证

APK 包名为 `org.mountaintraveler.snowgarden.phase2`，版本 0.5.7.1，版本号 22。面向 Android 7.0 及以上、支持 OpenGL ES 3.0 的 ARM64、ARMv7 或 x86_64 设备。最低 API 24，目标 API 35。横屏沉浸模式，仅申请联网权限。

在手机上打开 APK 并按系统提示安装，或在已授权的测试设备上使用下列命令。将 `SERIAL` 替换成列表中对应的序列号。

```powershell
$adb = ".\tmp\android\sdk\platform-tools\adb.exe"
& $adb devices -l
& $adb -s SERIAL install -r .\dist\Phase5.7.1\MountainTraveler-Phase5.7.1.apk
& $adb -s SERIAL shell am start -W -n org.mountaintraveler.snowgarden.phase2/com.godot.game.GodotApp
```

检查横屏、刘海避让、双指移动与攻击、中文输入、返回键及切后台暂停、进程结束后重启恢复。测试触控、温升与长时间帧率仍需真实手机，模拟器性能不能作为手机指标。实际验证范围见 [Phase 5.7.1 验收报告](phase571-report.md)。

## 5.7.1 内部验收包

[下载 APK](https://raw.githubusercontent.com/1148514800/AI-phone-game/67a031ada3670e13aa0a15e2c0471446b830169c/MountainTraveler-Phase5.7.1.apk)。在隔离的 Android 11 ARM64 模拟器上从 0.5.7 原地更新，未删除旧档。[签名、对齐、权限、版本和安装输出](../evidence/phase571/install.txt)。应用包名不变，证书指纹需与旧版匹配。未更改存档格式。请先备份，遇签名冲突停止安装并保留原应用，参见下面的 5.2 迁移说明。切勿卸载或清除数据。

## 5.7 安装、签名与迁移（历史）

[APK 参数与校验](../evidence/phase57/apk.txt) · [安装记录](../evidence/phase57/install.txt) · [手机旧包只读核对](../evidence/phase57/phone-signature.txt) · [独立联网](gateway57.md)

本次 macOS 内部测试签名与本机 5.6 以及手机上读取的 5.0 应用签名相同。Android 11 ARM64 模拟器全新安装冷启动 709 ms，另一台模拟器从 5.6 原地更新后冷启动 1161 ms，各为单次记录。[第 135 代](../evidence/phase57/old56.png)在[覆盖后](../evidence/phase57/upgrade57.png)可继续，移动并存档后[冷启动第 143 代](../evidence/phase57/upgrade-reload.png)。未在实体手机安装，也未从手机读取玩家存档。签名相同不能保证特定系统允许安装或任意坏档均可恢复。

游戏只轮换 12 位正数编号的五代 .sav。新快照经过摘要、结构校验、写回比对和改名才成为新一代。读档从最新一代开始，无法读取时尝试较早快照。五代都坏时停止写入，保留原档供排查。升级前如有系统或原版备份渠道请先备份。异签名 Windows 版本按下方 5.2 的三步方案处理，当前没有旧私钥或可用的跨签迁移包，禁止卸载换签。

## 5.6 签名与迁移（历史）

本机 5.5 和 5.6 使用相同内部测试证书。[证书对照](../evidence/phase56/signatures.txt) · [安装记录](../evidence/phase56/install.txt) · [最后覆盖后恢复鱼骨导航](../evidence/phase56/upgrade56.png)。旧档首次进入自动初始化寻迹，保留原任务。请先备份，证书不同、版本回退或系统拒绝安装时保留原版及其数据。临时调试连接见 [USB HTTPS](usb56.md)。

## 5.5 签名与迁移（历史）

检查本次[证书对照](../evidence/phase55/signatures.txt)和[安装记录](../evidence/phase55/install.txt)。本机 5.4 与 5.5 使用同一内部测试证书。请保留原应用和本地数据，只有原签名匹配时才能覆盖。新版本从旧档初始化事件簿，不补写历史承诺。升级前保留原版备份，未验证降级。

## 5.4 签名与迁移（历史）

本机 0.5.3 和 0.5.4 的[开发签名一致](../evidence/phase54/signatures.txt)。Harbor 模拟器执行[覆盖安装](../evidence/phase54/install.txt)，旧存档第 34 代继续到第 67 代。仅对同包名、同签名、允许升级的设备成立。来源不明的旧版请先核对证书，签名不同请保留原安装和数据，用原证书签出兼容版本。没有获得历史私钥时不要卸载。

## 5.3 签名与迁移（历史）

[签名记录](../evidence/phase53/signatures.txt)与[覆盖安装记录](../evidence/phase53/install.txt)对应本机 2D 版本。从 5.2 的第 24 次保存继续，完成水井交互，保存退出后仍可读取第 34 次保存。5.3 仍使用已有内部开发签名。遇到其他证书的旧包请保留原安装和数据，按下方迁移说明处理。

## 5.2 签名与迁移（历史）

两端构建脚本支持成组设置 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER` 和 `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`。请从私密环境注入已有签名文件的绝对路径、别名和口令。2D 未指定时使用本机测试密钥，Windows 首次构建可能生成新密钥。单靠文件名或别名无法确认兼容。分发前设置 `MT_EXPECTED_CERT_SHA256`，脚本将校验证书指纹，不匹配时停止发布。3D 脚本使用同一检查程序。私钥和密码不随源码分发。

[证书实测](../evidence/phase51/signatures.txt) 按文件区分同名历史构建。以下为开发证书 SHA-256。

| 来源 | 指纹 |
| --- | --- |
| 当前 macOS 本地 2.0、2.1、4.1、4.2、5.0、5.1 和 5.2 产物 | `6b4440660401530ecf1a0df7dccf5a9672d29595c578ea453355153de0011283` |
| 本地 1.1 产物及 Windows 2.0、3.1、4.0、4.1 归档记录 | `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1` |

1. 对照已安装包的 `apksigner verify --print-certs` 结果、包名与版本号。[同签覆盖实测](../evidence/phase52/install.txt)在 Android 11 模拟器将 2D 和 3D 分别从 5.1 升到 5.2，见[新版证书](../evidence/phase52/signatures.txt)。3D 融合包使用独立包名，与旧实验包、2D 均可共存。
2. 指纹不同或不明时保留原应用和数据，停止覆盖。不要卸载、降级或清除数据。当前缺少历史 Windows 私钥。可在原开发环境找回密钥并核对指纹后，使用旧证书单独签发同包名升级版。
3. 若将来需要跨证书迁移，可用旧证书签发带离线导出的过渡版。仅导出旅程快照与校验清单到用户选择的位置，排除连接凭据和密钥。保留原件，核对副本摘要，在可共存的新包的空槽中验证结构、世界编号、队伍、任务和账本，再保存并重启读回。验收前一直保留旧包。这条跨证书途径是方案，当前未提供过渡版。旧包没有导出能力且无法找回私钥时，无法保证迁出 Android 私有目录的存档。
