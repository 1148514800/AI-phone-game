# 山外旅人 · 盛夏的雪园

Phase 1.1 内部试玩版 0.1.1，Android 横屏。你是会用火的旅人。山脚的泉水断了，山顶却在下雪。和夏芒一起顺着水路找出原因，把霜晶带回折枝驿。

[手机试玩指南](docs/phase11-play.md) · [伙伴连接](docs/phase11-gateway.md) · [开发与验证报告](docs/phase11-report.md) · [测试证据](evidence/phase11/) · [素材登记](docs/ninja.md) · [Android 构建](docs/android.md)

## 立即试玩

本机交付目录为 `dist/Phase1.1/`。安装 `MountainTraveler-Phase1.1.apk`。已有本项目 0.1.0 的玩家可直接覆盖安装，保留旧档。要重玩开场，打开「暂停 → 切换旅程 → 前往旅程二」。首次游玩点「走进折枝驿」，沿金色箭头找夏芒，出北门试试火球。Windows 预览包解压后运行 SnowGarden.exe。

夏芒默认用本地规则行动。真实云端决策已用桌面游戏和本机临时网关联调，手机连接需要单独启动网关。游戏不包含供应商密钥。Android 9 模拟器验证了覆盖安装和续档，实体手机待测。

![折枝驿 · 0.1.1 Android 9 模拟器续档](evidence/phase11/android/11-continue.png)

本仓库提供源码和验证记录，交付目录中的大文件独立打包。[旧版 0.1.0 发布页](https://github.com/1148514800/AI-phone-game/releases/tag/v0.1.0) 和 [首版报告](docs/report.md) 仅供对照。

## 工程

- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，地图 80 × 132，底图每格 16 像素，HUD 单独布局。
- `game/expedition.gd` 组织远征，`combat.gd` 计算战斗，`spell_art.gd` 绘制法术，`scouting.gd` 处理伙伴的自主行动。它们沿用 `travel.gd` 内的库存、事件、约定和提交逻辑。快照写入见 `vault.gd`。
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

验证脚本会开启本机回环 Mock、执行独立进程中断测试、运行带图形界面的脚本化触控试玩，把结果写到 `evidence/phase11`。每次使用单独测试档。重录需约 1 GB 临时空间，执行以下命令会重写同名演示和截图。

```powershell
& $godot --path game --script tests/touch_run.gd --fixed-fps 30 --resolution 1280x720 --disable-vsync --quit-after 6500 --write-movie ../tmp/outing.avi
ffmpeg -i tmp/outing.avi -vcodec libx264 -threads 6 -preset veryfast -crf 19 -pix_fmt yuv420p -acodec aac -b:a 144k -movflags +faststart -y dist/Phase1.1/Playthrough.mp4
```

重录使用自动操作的桌面版，固定时间步长。预览工具 `preview.gd` 可以直接切换到指定位置检查 UI，交付演示使用 `touch_run.gd` 从起点实际行走。
