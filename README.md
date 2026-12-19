# 山外旅人 · 盛夏的雪园

Phase 1 内部试玩版 0.1.0，Android 横屏，单人本地世界。首段远征从折枝驿出发，查证盛夏降雪与回水停滞的关系，把一枚霜晶带回柜台。

## 立即试玩

[下载 Android APK](https://github.com/1148514800/AI-phone-game/releases/download/v0.1.0/MountainTraveler-Phase1.apk) · [Windows 试玩包](https://github.com/1148514800/AI-phone-game/releases/download/v0.1.0/Windows-Preview.zip) · [试玩录像](https://github.com/1148514800/AI-phone-game/releases/download/v0.1.0/Playthrough.mp4) · [全部文件及校验值](https://github.com/1148514800/AI-phone-game/releases/tag/v0.1.0)

在 Android 手机上打开 APK 安装。首次启动无需网络或账户。点击「走进折枝驿」，左手拖动向右上走，靠近橙衣的夏芒，点击右下方金色「夏芒」按钮。也可以直接北行。

这是开发签名的试玩版。已在 Android 7 和 9 的 x86_64 模拟器验证基础操作。夏芒默认在本地行动，云端协商需要另行配置网关。实体手机和真实云模型调用尚未验证。

![折枝驿 · Android 9 模拟器截图](evidence/android/api28-inn.png)

[试玩指南](docs/play.md) · [开发与验证报告](docs/report.md) · [素材登记](docs/ninja.md) · [Android 构建](docs/android.md) · [可选模型网关](gateway/README.md)

## 工程

- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，地图 80 × 132，底图每格 16 像素，HUD 单独布局。
- `game/expedition.gd` 处理远征、战斗和规则伙伴。它沿用 `travel.gd` 内的库存、事件、约定和提交逻辑。快照写入见 `vault.gd`。
- `game/ai.gd` 校验协商意向，`gateway/` 提供可选 FastAPI 服务与独立费用账本。游戏不内置供应商密钥。
- `game/tests/` 包含逻辑、异常和图形回归。Android 导出排除此目录。仓库根目录保留原始方案和 30 页设计报告。

## Windows 复现

首次在新环境构建时用 `& .\tools\build.ps1 -Prepare`。本机已有工具可直接用 `& .\tools\build.ps1`。测试用 Python 3.13，详细设置见网关文档。

```powershell
$godot = '.\tmp\android\engine\Godot_v4.5.1-stable_win64_console.exe'
& $godot --path game --import --headless
& $godot --path game
python -m venv tmp/gateway/.venv
& .\tmp\gateway\.venv\Scripts\python.exe -m pip install -r gateway/requirements.txt
python tools/verify.py
```

验证脚本会开启本机回环 Mock、执行独立进程中断测试、运行带图形界面的脚本化触控试玩，把结果写到 `evidence`。每次使用单独测试档。重录需约 1 GB 临时空间，执行以下命令会重写同名演示和截图。

```powershell
& $godot --path game --script tests/touch_run.gd --fixed-fps 30 --resolution 1280x720 --disable-vsync --quit-after 6500 --write-movie ../tmp/outing.avi
ffmpeg -i tmp/outing.avi -vcodec libx264 -threads 6 -preset veryfast -crf 19 -pix_fmt yuv420p -acodec aac -b:a 144k -movflags +faststart -y dist/Playthrough.mp4
```

重录使用自动操作的桌面版，固定时间步长。预览工具 `preview.gd` 可以直接切换到指定位置检查 UI，交付演示使用 `touch_run.gd` 从起点实际行走。
