# 山外旅人 · 同路人

Phase 3.2 内部试玩版 0.3.2 · Android 横屏 · 基于 phase-3.1 的 a07a37b

[试玩指南](docs/phase32-play.md) · [开发与验证报告](docs/phase32-report.md) · [实测记录](evidence/phase32/) · [服务端部署](gateway/README.md) · [美术登记](docs/ninja.md) · [Android 构建](docs/android.md) · [首章攻略](docs/chapter20.md)

## 从小队委托开始

打开「冒险者公会 → 小队委托」。可以在折枝驿邀请身边的旅人，也可以关掉面板，等旅人自行商议。谈成后靠近队员加入，沿着领队的路线出发。瞄准委托魔物施法，返驿后到「风闻录」看分成。独自响应、拒绝或旁观也会留下不同的经历。原来的雪园和东境剧情仍然开放。

本地试玩包在 `dist/Phase3.2`，Android 使用与 3.1 相同的应用标识和证书，覆盖安装时保留应用数据。全新工作区需自行构建。凭证和签名不入库。离线规则可运行完整冒险，云端需要自行部署受信任的 HTTPS 游戏网关。

## 工程

- `game/project.godot` 用 Godot 4.5.1 stable 打开。Windows 构建工具由下方命令安装到 `tmp/android`。仓库和源码压缩包不含临时工具、开发签名、缓存和存档。
- `game/main.gd` 路由输入、暂停、音频和界面，`hud.gd` 绘制中文触控界面，`landscape.gd` 绘制图块、人物和效果。
- `game/valley.gd` 定义地形、碰撞、交互点与导航。世界以格为单位，山谷旧坐标保留，整张导航网格 140 × 132，底图每格 16 像素，HUD 单独布局。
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

验证脚本运行本机离线测试，包括回环 Mock、存储中断、多分辨率图形回归及桌面性能采样。脚本使用单独测试旅程，结果写入 `evidence/phase32`。以下命令均从工程根目录执行。

- `python evidence/phase32/review.py` 离线核验已保存的真实模型回执，生成可交互的 AI-Journeys.html。
- `python evidence/phase32/compare.py` 用最终 APK 的游戏资源，在桌面引擎运行三个没有玩家指令的本地规则对照世界。
- `python evidence/phase32/replay.py` 在桌面引擎中加载 APK 游戏资源，运行触控组队全程回放。
- `python evidence/phase32/record.py` 用本地规则录制招募和共同出征两段演示。会覆盖同名演示与截图，需预留临时空间和 FFmpeg。
- `tools/trial32.py` 是与上述离线脚本隔离的模型联调驱动。默认仅访问临时本机 Mock。真实模式需要额外授权，已有的两份实测记录不会被覆盖。
