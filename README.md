# 山外旅人 · 盛夏的雪园

Phase 2.3.1 试玩版 0.2.3.1 · Android 横屏 · 基于 phase-2.3 的 938649c

[手机操作](docs/phase231-play.md) · [行旅图](docs/map21.md) · [首领攻略](docs/boss22.md) · [首章攻略](docs/chapter20.md) · [开发与验证报告](docs/phase231-report.md) · [实测记录](evidence/phase231/) · [网关配置](gateway/README.md) · [素材登记](docs/ninja.md) · [Android 构建](docs/android.md)

## 开始游戏

安装本地交付目录 `dist/Phase2.3.1/` 的 MountainTraveler-Phase2.3.1.apk。如果已安装本项目 0.2.3、0.2.2、0.2.1 或 0.2.0，请保留数据直接覆盖。1.1 和 2.x 属于两个独立应用。

连接可用网关后，可以先不组队，在公会接下西桥采药委托，看看谁会主动邀你出发。离线可在公会邀约休整中的石遥，试试跟随和救援。离队后，可在公会给已出发的乌澈传话「来找我」，看看他能否抽身与你会合。点路上的头像消息继续追问。挑战霜羽守卫时先看清锁定的人，再躲开二阶段外环，抓住绿色反击窗口。

默认本地可玩。五人真实模型验证在桌面 Godot 运行，客户端不包含供应商密钥。没有预置公网账户。手机独立联网需要可达的 HTTPS 网关，支持单行配对和 [Android 加密保存](docs/link22.md)。发布材料中的 AI-Comparison.html 可以离线回看已记录的对照样本。

## 工程

- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，地图 80 × 132，底图每格 16 像素，HUD 单独布局。
- `game/expedition.gd` 组织远征，`council.gd` 安排模型调用与现场决策，`parley.gd` 显示公会传话，`atlas.gd` 显示目标和路线，`boss.gd` 处理首领阶段，`guild.gd` 调度五人的行程、物资、关系与记忆，`guild_ui.gd` 提供公会和旁观界面，`chapter.gd` 与 `chapter_ui.gd` 处理种园和调水，`party.gd` 统一战斗和互救，`combat.gd` 计算战斗，`spell_art.gd` 绘制法术，`scouting.gd` 处理伙伴的自主行动。它们沿用 `travel.gd` 内的库存、事件、约定和提交逻辑。快照写入见 `vault.gd`。
- `game/request_pool.gd` 分配两个请求通道与待发消息，`game/ai.gd` 校验协商意向，`road_call.gd` 显示途中行动和会合邀请，`link_session.gd` 管理配对与恢复，`gateway/` 提供可选 FastAPI 服务与独立费用账本。游戏不内置供应商密钥。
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

验证脚本会开启本机回环 Mock、执行独立进程中断测试、运行带图形界面的脚本化触控试玩，把结果写到 `evidence/phase231`。每次使用单独测试档。运行 `python evidence/phase231/record.py` 可重录四条试玩路线。请预留 3 GB 临时空间，执行以下命令会重写同名演示和截图。

```powershell
& $godot --path game --script tests/touch_run.gd --fixed-fps 30 --resolution 1280x720 --disable-vsync --quit-after 9500 --write-movie ../tmp/outing.avi
ffmpeg -i tmp/outing.avi -vcodec libx264 -threads 6 -preset veryfast -crf 19 -pix_fmt yuv420p -acodec aac -b:a 144k -movflags +faststart -y dist/Phase2.3.1/Playthrough.mp4
```

重录使用自动操作的桌面版，固定时间步长。预览工具 `preview.gd` 可以直接切换到指定位置检查 UI，交付演示使用 `touch_run.gd` 从起点实际行走。

重录两场受控首领战使用 `tests/boss_run.gd`，输出名为 `Bosses.mp4`。重录地图与公会传话使用 `tests/letters_run.gd`，输出名为 `Guild.mp4`。请先创建目标目录。独立 Windows 预览与 APK 资源回放通过 `python evidence/phase231/preview.py` 和 `python evidence/phase231/replay.py` 生成。队伍邀约演示入口是 `game/tests/team23_run.gd`，生成 Team.mp4。

`tools/verify.py` 的回归只使用本机服务。真实联调的原始轨迹及账本在 `evidence/phase231/old` 和 `evidence/phase231/new`。离线运行 `python evidence/phase231/review.py` 可复核记录并生成交互回看。两版 APK 的摘要在各自的 ledger.json。真实模型实验需要单独授权，见开发报告。
