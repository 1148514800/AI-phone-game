# 白帆 · 沉书礁

本分支为独立 3D 融合实验，使用分支内的 2D 世界代码。Android 包 org.mountaintraveler.whitesail.fusion 仅含 arm64-v8a。首次启动从随包提供的 2D 测试快照建立专用副本。可离线运行，所有进度都留在实验包内。

## 运行

在源码根目录运行，准备 Python 3 和 Godot 4.5.1 stable。每次更新 game 或 sky 后重新执行准备步骤。用编辑器直接打开生成的 tmp/white51/project.godot，或执行以下命令。

```sh
python3 sky/prepare.py
godot --headless --path tmp/white51 --import
godot --path tmp/white51
```

左侧拖动前进，右侧滑动控制镜头。走近涟青，点「交谈」再点「结伴」。一起穿过鸟居，远处点火球，近身按住斩，紫刺飞来时闪避。走到蓝灯前取信，转身过桥回到月盐邮船寄信卖盐，点「读档」检查结果。完成后可点「重温」新开副本。键盘支持 WASD、J、K、空格、E、R 读档和 C 回正。

## 复现与构建

```sh
godot --headless --path tmp/white51 --script tests/bridge51.gd -- "$PWD/evidence/phase51/shore51.sav"
godot --path tmp/white51 --resolution 1280x720 --script tests/touch.gd -- bench
godot --path tmp/white51 --resolution 1024x576 --fixed-fps 30 --disable-vsync --script tests/touch.gd --write-movie "$PWD/tmp/demo.avi" -- replay
```

准备同版 Android 模板、JDK 17、SDK 35 与 Build Tools 35.0.0，在 Godot 配置导出工具路径。按 build.sh 开头设置环境变量，用 MT_EXPECTED_CERT_SHA256 指定证书指纹，执行 `bash sky/build.sh "$PWD/dist/Phase5.1/WhiteSail-3D-5.1.apk"`。不随源码分发签名文件。

[玩法与测量](../docs/fusion51.md) · [共享核心](../docs/architecture51.md) · [验收记录](../evidence/phase51/sky/)
