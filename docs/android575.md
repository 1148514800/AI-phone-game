# 5.7.5 Android 安装记录

两包来自同一份 [51fdc72 游戏源码](https://github.com/1148514800/AI-phone-game/commit/51fdc7248b52c70afa63d24ffbcbb46b3799e52f)。首次构建 40224b1 在另一条长测中出现送粮记忆无法保存的缺陷，已被后续版本替换。请认准下表的 SHA-256。各候选包的版本号都为 0.5.7.5，仅看设置里的版本号无法区分。

| 文件 | 字节 | SHA-256 |
|---|---:|---|
| [独立安装](https://raw.githubusercontent.com/1148514800/AI-phone-game/34499b99d86ee3b461e6ea3fc83d97f430bfd0ed/MountainTraveler-Phase5.7.5-Standalone.apk) | 98,991,564 | `34c7960af20e8d6e1d8884f0b666d8010d841fc0753c2ef13f17faf63c4a367f` |
| [常规更新](https://raw.githubusercontent.com/1148514800/AI-phone-game/34499b99d86ee3b461e6ea3fc83d97f430bfd0ed/MountainTraveler-Phase5.7.5.apk) | 98,991,564 | `cdcbe83c4b48d15915a4af9015f5356c2384299da3507dca15ae00298ac1e224` |

- 版本码 26。独立版包名为 `org.mountaintraveler.snowgarden.personal`，常规版为 `org.mountaintraveler.snowgarden.phase2`。最低 API 24，目标 API 35，包含 arm64-v8a、armeabi-v7a、x86_64。
- 沿用 5.7.4 个人试玩签名，证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。两包 v2、v3 均验证通过。Keystore 组件、加密连接脚本与新增脚本均在 APK 内。逐项解包检查供应商密钥格式，命中数为零。签名文件未入库。
- [构建与签名数据](../evidence/phase575/packages.json) · [GitHub 实际下载回验](../evidence/phase575/download.txt) · [Android 安装、回读和操作时间线](../evidence/phase575/android/verification.txt)

## 模拟器过程

隔离的 Android 7.0 x86_64 虚拟设备，768 × 432 横屏，单核、软件模拟，无可见窗口。两个已有应用均按 5.7.4 → 首次候选 → 存档修复版 → 镜头优化版 → 地点校验版的顺序原位更新，全程保留应用数据。不涉及卸载、清空、回退或从模拟器提取密钥。首装时间未变。最后从系统安装路径读回每个 base.apk 的完整字节，散列与上表相同。

| 旅程 | 5.7.4 | 存档修复后 |
|---|---|---|
| 常规版 | [灯河镇，3 分 34 秒，第 154 代](../evidence/phase575/android/frame-before575-regular.png) | [灯河镇，3 分 34 秒，第 154 代](../evidence/phase575/android/frame-final575-regular.png) |
| 独立版 | [折枝驿，4 分 16 秒，第 174 代](../evidence/phase575/android/frame-before575-personal.png) | [折枝驿，4 分 16 秒，第 174 代](../evidence/phase575/android/frame-final575-personal.png) |

存档修复版独立包实测[继续旅程](../evidence/phase575/android/frame-world575.png)、[手动暂停](../evidence/phase575/android/frame-pause575.png)、[切后台再返回](../evidence/phase575/android/frame-resume575.png)。进入伙伴连接时，截图工具无法取得可解码的图片，复查窗口标记含 FLAG_SECURE，未绕过保护。退回后强制结束进程，重新打开[恢复至第 178 代](../evidence/phase575/android/frame-cold575.png)。常规版验证到旧档启动。

完成镜头优化后，用 06067b1 两包各做了一次覆盖。常规版[仍在第 154 代](../evidence/phase575/android/frame-release575-regular.png)，独立版[从第 178 代继续](../evidence/phase575/android/frame-release575-personal.png)。在独立版重新实测[进入世界](../evidence/phase575/android/frame-lastplay575.png)、[暂停](../evidence/phase575/android/frame-lastpause575.png)、[HOME 返回](../evidence/phase575/android/frame-lastresume575.png)和[强停重启](../evidence/phase575/android/frame-lastcold575.png)。进程从 2696 换为 2841，重启后仍是 4 分 32 秒、第 182 代。

## 交付版 51fdc72

两包均用 install -r 更新，安装返回成功，读回两个 APK 核验 SHA-256 一致。[常规版](../evidence/phase575/android/frame-ship575-regular.png)仍然显示第 154 代，启动时模拟器的 am start -W 有一次等待超时，随后截图和进程检查证实应用已打开。[独立版](../evidence/phase575/android/frame-ship575-personal.png)从第 182 代继续，[进入驿站](../evidence/phase575/android/frame-shipplay575.png)并[手动暂停](../evidence/phase575/android/frame-shippause575.png)，[切后台返回](../evidence/phase575/android/frame-shipresume575.png)后强停再[冷启动](../evidence/phase575/android/frame-shipcold575.png)，进程号 2741 → 2882，恢复到 4 分 40 秒、第 184 代。该软件模拟器速度很慢，启动等待不能用来估计真机耗时。

## 验证范围

本轮真实付费长测使用 c1536f4 桌面游戏的内置直连客户端，另在镜头版 06067b1 上进行了真实重载追问。交付版 51fdc72 增补了地区事实校验，已用原始回复作本地复测。安卓部分为离线安装、存档和生命周期测试，未在 Android 重新输入真实密钥或执行付费请求。公网游戏网关没有部署。真实手机的首次安装、输入法、安全区、多指、4G/5G 切换、系统杀后台、Keystore 跨重启、功耗和温升都需要后续测试。桌面和软件模拟器的数据无法给出手机帧率承诺。
