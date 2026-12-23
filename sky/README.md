# 白帆 · 潮绫群岛 5.2

独立实验包 org.mountaintraveler.whitesail.fusion。启动时从随包 5.1 测试旅程建立 archipelago52 副本。第一站是白帆渡。可以追踪人物、邀请同行，在书房取信，也可以先去盐栈或独自上山。

在本分支根目录执行以下命令。需要 Python 3 与 Godot 4.5.1 stable，更新 game 或 sky 后重新准备。

```sh
python3 sky/prepare.py
godot --headless --path tmp/harbor52 --import
godot --path tmp/harbor52
```

## 回放与性能测试

```sh
godot --headless --path tmp/harbor52 --script tests/bridge51.gd -- "$PWD/evidence/phase51/shore51.sav"
godot --path tmp/harbor52 --resolution 1280x720 --script tests/touch.gd -- bench quick
godot --path tmp/harbor52 --resolution 1280x720 --script tests/touch.gd -- bench quick low
godot --path tmp/harbor52 --resolution 1024x576 --fixed-fps 30 --disable-vsync --script tests/touch.gd --write-movie "$PWD/tmp/demo.avi" -- replay
```

实时时钟测试使用前 38 条操作。已保存的桌面画质偏好优先，查看日志 START quality 确认。完整回放使用固定步长、独立旅程和屏幕触控，录像为离线世界。

## Android

使用同版 Android 模板、JDK 17、SDK 35 和 Build Tools 35.0.0，在 Godot 设置导出工具路径。按 build.sh 开头设置环境变量，用 MT_EXPECTED_CERT_SHA256 指定证书指纹，执行 `bash sky/build.sh "$PWD/dist/Phase5.2/WhiteSail-3D-5.2.apk"`。签名文件由构建者保管。

[玩法和性能](../docs/fusion52.md) · [共享人物](../docs/architecture52.md) · [验收报告](../docs/phase52-report.md)
