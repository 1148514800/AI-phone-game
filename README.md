# 山外旅人 · 月弦遗歌

Phase 4.1 内部试玩版 0.4.1 · Android 横屏 · 基于 phase-4.0 的 8969776

[试玩指南](docs/phase41-play.md) · [开发报告](docs/phase41-report.md) · [世界对照](docs/worlds41.md) · [实测记录](evidence/phase41/) · [网关部署](docs/gateway41.md) · [素材登记](docs/ninja.md) · [Android 构建](docs/android.md)

## 听见第一声铃

从折枝驿向右上方走，找一盏挂红穗的旧灯。点灯或请附近的队友扶稳灯架。拿到月芯后，留一个落点，冲过敌人，再点「折返」。左侧「传闻」可以追踪其他遗迹。雪园的水路和东行商队仍然各自开放。

本地试玩文件放在 `dist/Phase4.1`。Android 沿用 4.0 的应用标识和开发签名。全新工作区需自行构建。本地规则无需联网，真实模型需要可信的 HTTPS 游戏网关。供应商凭证和签名不入库。

## 工程

- `game/echo.gd` 和 `echo_art.gd` 处理四处遗迹、镜魇、月返、分粮与终章。`life41.gd` 将亲历与传闻、研究实践和行会关系带入人物下一次选择。
- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，山谷旧坐标保留，整张导航网格 140 × 132，底图每格 16 像素，HUD 单独布局。
- `game/supply.gd` 管理生产、报价、运力订单和三家商号的平衡表。`society.gd` 管理个人收入、公共预算、行会、搬运路线和凭据复核。`vocation.gd` 管理五个角色的目标期限，`ledger_ui.gd` 呈现商路和行会。
- `game/tales.gd` 管理公告、协商承诺、关系、结算和校验。`parley32.gd` 提供双方行动与上下文，`band.gd` 执行小队战斗和互救，`chronicle.gd` 显示委托、组队和风闻录。
- `game/study.gd` 管理装备和熟练度，`codex.gd` 处理术典与互学，`apprentice.gd` 组织人物成长，`lore_art.gd` 绘制新书页与折光兽。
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

验证脚本在本地运行，包括回环 Mock、存档、进程中断、触控与性能检查。使用独立测试旅程并重写 evidence/phase41 中的离线回归记录。以下脚本从工程根目录运行。

- `python evidence/phase41/worlds.py` 在桌面加载最终 APK 资源，用三种种子自动运行 3,600 游戏秒，重建长期运行日志。
- `python evidence/phase41/replay.py` 在桌面重放 APK 资源上的完整新旅程。`python evidence/phase41/alternate.py` 定点验证行商结局。`python evidence/phase41/branch.py` 对照同种子的两种开局选择。
- `python evidence/phase41/record.py` 使用真实游戏操作、固定步长与本地规则连续录制一段完整旅程。需 FFmpeg 和临时磁盘空间，脚本会覆盖同名演示与截图。完成后可运行 `python evidence/phase41/highlights.py` 导出短片。
- `python evidence/phase41/review.py` 离线复核实测回执与世界账目，生成交互记录。不调用供应商。
- `tools/trial41.py` 默认只访问临时回环 Mock。真实上游模式需要另行授权与凭证，已保存的实测记录不会被覆盖。
