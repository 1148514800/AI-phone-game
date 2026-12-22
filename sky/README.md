# 白帆试境

Godot 4.5.1 独立第三人称实验。打开本目录下的 project.godot 即可运行。安装包仅含 arm64-v8a，包名为 `org.mountaintraveler.whitesail.lab`，不会读写《山外旅人》正式存档。玩法不需要网络，退出后重新开始。

左侧拖动行走，右侧横滑转向、竖滑改变镜头高度，右上角可回正。走近涟青接下任务，穿过鸟居，在 13 步内施放蓝焰，近身按住斩，红圈收拢时闪避。点灯后镜头转向来路。回到涟青身边交付，再用灯铢买米汤。键盘可用 WASD、J、K、空格、E，R 重新开始。电脑也可用鼠标操作屏幕按钮。

- `island.gd` 用几何体和材质构造角色、建筑、海岛与远景。静态元素用 MultiMesh 合批。
- `main.gd` 负责堆叠动作、相机、输入、敌人预警、任务与小额消费。每三秒输出一次实测平均帧率。
- `overlay.gd` 负责投影标记、触控面板和攻击预警。
- `tests/demo.ndjson` 是看图操作积累的触控序列。构建中排除了 tests 目录。

## 复现

在本目录下运行。性能复测按实际时钟发触控，录像按固定步长发触控。实际帧率会影响按键与敌人攻击的相位。

```sh
godot --headless --import
godot --resolution 1280x720 --script tests/touch.gd -- bench
godot --resolution 1024x576 --fixed-fps 30 --disable-vsync --script tests/touch.gd --write-movie "$PWD/../demo.avi" -- replay
```

构建时安装同版 Android 导出模板、JDK 17、SDK 35 与 Build Tools 35.0.0，在 Godot 配置导出工具路径。按 build.sh 开头设置环境变量，再执行 `bash build.sh`。不分发签名密钥。

造型、配色与动作均为本次程序化制作。中文字体及许可、图标、音效、音乐沿用项目 4.2 的本地资源，许可文本随包保留。原型采用规则行为，不包含大模型、多人同步、完整商会或存档系统。
