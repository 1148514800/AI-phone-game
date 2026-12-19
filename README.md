# 山外旅人 · 盛夏的雪园

Phase 2.0 内部试玩版 0.2.0，Android 横屏。你抵达折枝驿时，五位冒险者已经各有打算。跟着夏芒找回山泉，或加入石遥的采药队，去看看西桥北岸发生了什么。

[手机试玩指南](docs/phase20-play.md) · [首章攻略](docs/chapter20.md) · [开发与验证报告](docs/phase20-report.md) · [测试证据](evidence/phase20/) · [模型网关](gateway/README.md) · [素材登记](docs/ninja.md) · [Android 构建](docs/android.md)

## 开始游戏

本机试玩包在 `dist/Phase2.0/`，安装 `MountainTraveler-Phase2.0.apk`。桌面图标为「山外旅人 2」。它与 [Phase 1.1](https://github.com/1148514800/AI-phone-game/releases/tag/v0.1.1) 分开安装和存档，不会自动导入原应用的私有数据。两个应用都可以保留。

点「走进折枝驿」，等几秒后打开右上角「冒险者公会」。点任意头像看行程或旁观。想亲自加入就靠近准备出发的人。面板打开时游戏暂停。默认本地规则可完成全部路线。需要真实模型时，在「伙伴连接」里填写自建 HTTPS 网关域名和游戏令牌。供应商密钥仅由服务端持有。

## 工程

- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，地图 80 × 132，底图每格 16 像素，HUD 单独布局。
- `game/expedition.gd` 组织远征，`guild.gd` 调度五人的行程、物资、关系与记忆，`guild_ui.gd` 提供公会和旁观界面，`chapter.gd` 与 `chapter_ui.gd` 处理种园和调水，`combat.gd` 计算战斗，`spell_art.gd` 绘制法术，`scouting.gd` 处理伙伴的自主行动。它们沿用 `travel.gd` 内的库存、事件、约定和提交逻辑。快照写入见 `vault.gd`。
- `game/ai.gd` 校验协商意向，`gateway/` 提供可选 FastAPI 服务与独立费用账本。游戏不内置供应商密钥。
- `game/tests/` 包含逻辑、异常和图形回归。Android 导出排除此目录。仓库根目录保留原始方案和 30 页设计报告。

## Windows 复现

请确保已安装 Python 3.11 以上、OpenSSL、Git，录屏编码使用 FFmpeg。首次在新环境构建时用 `& .\tools\build.ps1 -Prepare`。本机已有工具可直接用 `& .\tools\build.ps1`。测试用 Python 3.13，详细设置见网关文档。

```powershell
$godot = '.\tmp\android\engine\Godot_v4.5.1-stable_win64_console.exe'
& $godot --path game --import --headless
& $godot --path game
python -m venv tmp/gateway/.venv
& .\tmp\gateway\.venv\Scripts\python.exe -m pip install -r gateway/requirements.txt
python tools/verify.py
```

验证脚本会开启本机回环 Mock、执行独立进程中断测试、运行带图形界面的脚本化触控试玩，把结果写到 `evidence/phase20`。每次使用单独测试档。重录两条试玩路线请预留 3 GB 临时空间，执行以下命令会重写同名演示和截图。

```powershell
& $godot --path game --script tests/touch_run.gd --fixed-fps 30 --resolution 1280x720 --disable-vsync --quit-after 9500 --write-movie ../tmp/outing.avi
ffmpeg -i tmp/outing.avi -vcodec libx264 -threads 6 -preset veryfast -crf 19 -pix_fmt yuv420p -acodec aac -b:a 144k -movflags +faststart -y dist/Phase2.0/Playthrough.mp4
```

重录使用自动操作的桌面版，固定时间步长。预览工具 `preview.gd` 可以直接切换到指定位置检查 UI，交付演示使用 `touch_run.gd` 从起点实际行走。

重录多人行程时将脚本名换成 `tests/watch_run.gd`，输出名改为 `Adventurers.mp4`。Windows 预览与 APK 资源回放分别通过 `python evidence/phase20/preview.py` 和 `python evidence/phase20/replay.py` 生成。额外的旧版存档迁移测试使用原版源码压缩包，见 `evidence/phase20/migration.py`。常规回归不使用真实供应商。运行 `python tools/cloud20.py --live` 会请求付费模型，仅供已有授权和限定额度时使用。
