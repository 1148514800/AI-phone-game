# 山外旅人 · 灯河与沉钟

Phase 3.0 试玩版 0.3.0 · Android 横屏 · 基于 phase-2.3.1 的 877fd86

[试玩指南](docs/phase30-play.md) · [开发与验证报告](docs/phase30-report.md) · [实测记录](evidence/phase30/) · [网关部署](gateway/README.md) · [像素素材](docs/ninja.md) · [Android 构建](docs/android.md) · [原首章攻略](docs/chapter20.md)

## 开始游戏

本地交付目录 `dist/Phase3.0/` 中的 MountainTraveler-Phase3.0.apk 支持覆盖已有的 2.x 试玩版。请勿先卸载或清除存档。若从源码构建，请保留原签名。

新旅程可以北上寻找山泉或向东去灯河镇。两条路随时互通。老玩家点顶部目标栏，打开「远行手册」选择折枝驿路牌。到路牌后可以搭车，也可以沿山道步行。灯河公会有两份委托，林中和井下藏着法书，先探索再回来交差也可以。

五名冒险者会独自启程、在灯河镇换装备、带着见闻回来。离线可玩。真实推理需要自备 HTTPS 游戏网关，安装包不含供应商密钥，也没有预设公共账号。正式联网条件和测试范围见报告。

## 工程

- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，山谷旧坐标保留，整张导航网格 140 × 132，底图每格 16 像素，HUD 单独布局。
- `game/reach.gd` 管理种子、地标、状态和事件，`waybook.gd` 处理远行手册与交易，`roaming.gd` 定义人物远征。东境道路和美术见 `reach_land.gd`、`reach_tiles.gd`、`reach_art.gd`、`reach_sprites.gd`。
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

验证脚本会开启本机回环 Mock、执行独立进程中断测试、运行带图形界面的脚本化触控试玩，把结果写到 `evidence/phase30`。每次使用单独测试档。运行 `python evidence/phase30/record.py` 可重录东西两条试玩路线。请预留 3 GB 临时空间，执行以下命令会重写同名演示和截图。

```powershell
& $godot --path game --script tests/touch_run.gd --fixed-fps 30 --resolution 1280x720 --disable-vsync --quit-after 9500 --write-movie ../tmp/outing.avi
ffmpeg -i tmp/outing.avi -vcodec libx264 -threads 6 -preset veryfast -crf 19 -pix_fmt yuv420p -acodec aac -b:a 144k -movflags +faststart -y dist/Phase3.0/Playthrough.mp4
```

重录使用自动操作的桌面版，固定时间步长。预览工具 `preview.gd` 可以直接切换到指定位置检查 UI，交付演示使用 `touch_run.gd` 从起点实际行走。

`python tools/verify.py` 为离线回归，使用本机回环服务。运行 `python evidence/phase30/replay.py` 在桌面引擎中回放 APK 内的东行资源。运行 `python evidence/phase30/review.py` 可离线核对真实请求、回执、行动及交易回忆复测，重建交互报告。付费调用单独隔离，禁止将供应商密钥打入客户端。
