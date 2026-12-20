# 《山外旅人》角色与声音素材登记

本次选用 Pixel-Boy 与 AAA 制作的 [Ninja Adventure – Asset Pack](https://pixel-boy.itch.io/ninja-adventure-asset-pack)。作者页标注 [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/)，允许商用和修改，可保留来源致谢。版本核对日期为 2026-12-19。

本次取材自 [NinjaAdventure 素材目录](https://github.com/MarioLDD/Kuroshiro-adventure/tree/0476a561d5e6da477d5d2de2e738f0595754adbb/Assets/NinjaAdventure)，该目录保留了 [CC0 声明全文](https://github.com/MarioLDD/Kuroshiro-adventure/blob/0476a561d5e6da477d5d2de2e738f0595754adbb/Assets/NinjaAdventure/LICENSE.txt)。只选取此目录下的原始资源。该许可不适用于镜像项目的其他内容。本项目没有引入其工程、场景、脚本、Unity 元数据或角色设定。

## 选材与帧布局

| 工程资源 | 原文件（相对上述目录） | 用途 |
| --- | --- | --- |
| game/actors/hero.png | Actor/Characters/Hunter/SpriteSheet.png | 旅人，头巾与红发 |
| game/actors/xia.png | Actor/Characters/SorcererOrange/SpriteSheet.png | 夏芒，深色发髻与橙衣 |
| game/actors/hero_face.png、xia_face.png | 上述角色子目录内各自的 Faceset.png | 原图 38 × 38 头像 |
| game/actors/boar.png | Actor/Monsters/KappaRed/SpriteSheet.png | 岩背兽，红身、浅色背甲、尖牙 |
| game/actors/thorn.png | Actor/Monsters/HeartGreen/SpriteSheet.png | 棘藤，食人花式开合 |

每张动作表 64 × 96，按 16 × 16 格原像素取帧。四列自左向右为下、上、左、右。人物六行从 0 开始依次是待机、行走 A、行走 B、攻击、腾身、倒地。行走可按 0、1、0、2 循环。第 4 行可辅助表现闪避或施法，第 5 行共用正面倒地帧。怪物以同一接口重排行列，攻击取动作幅度最大的帧，末两行复用动作或待机。独立武器、技能和受击反馈由运行时叠加。

## 声音

| 工程资源（game/audio/） | 原文件 | 处理 |
| --- | --- | --- |
| village.ogg | Musics/4 - Village.ogg | 原始立体声，51.69 秒 |
| trail.ogg | Musics/13 - Mystical.ogg | 原始立体声，60 秒 |
| sword.wav | Sounds/Game/Sword2.wav | −12 dB |
| hit.wav | Sounds/Game/Hit.wav | −8 dB |
| dodge.wav | Sounds/Game/Hit5.wav | −3 dB |
| water.wav | Sounds/Game/Magic2.wav | 0 dB |
| ice.wav | Sounds/Game/Magic1.wav | +2 dB |
| success.wav | Sounds/Game/Success3.wav | −1 dB |
| collect.wav | Sounds/Game/Gold1.wav | +4 dB |
| alert.wav | Sounds/Game/Alert.wav | +4 dB |
| heal.wav | Sounds/Game/PowerUp1.wav | −6 dB |
| click.wav | Sounds/Menu/Menu3.wav | 0 dB |

短音效采用 44.1 kHz 单声道 16 位 PCM。两张头像、四张人物和怪物图表、十二个声音文件共 2,682,453 字节，统计不含导入缓存。

## 复建与检查

Godot 可直接导入已经选取的资源。若需从同一上游版本重新打包，在项目根目录用 Windows PowerShell 与 FFmpeg 执行以下命令。本次打包使用 FFmpeg 8.1.2。

```powershell
git clone --no-checkout --filter=blob:none https://github.com/MarioLDD/Kuroshiro-adventure.git tmp/art/cc0
git -C tmp/art/cc0 checkout 0476a561d5e6da477d5d2de2e738f0595754adbb -- Assets/NinjaAdventure
./tools/actors.ps1
```

初次打包后逐格比对了 96 格 RGBA 像素，均非空并与对应源帧相同。两张头像与原文件字节相同。使用 libsndfile 解码全部 12 个音频，采样率均为 44.1 kHz，无空片段，短音效峰值介于 −13.5 和 −5.9 dBFS。以上是资源层检查，实际移动设备的混音效果仍需试听。

## 地形、字体与开场

- 地图引用同一 CC0 包里的 [Backgrounds/Tilesets](https://github.com/MarioLDD/Kuroshiro-adventure/tree/0476a561d5e6da477d5d2de2e738f0595754adbb/Assets/NinjaAdventure/Backgrounds/Tilesets) 下的 Pipes、TilesetElement、TilesetFloor、TilesetHouse、TilesetNature、TilesetWater。六个 PNG 与来源逐字节核对。工程用图块和矩形区域选取、排列和绘制，路线及装饰布局独立制作。
- [Noto Sans SC 可变字体](https://github.com/google/fonts/tree/main/ofl/notosanssc) 来自 Google Fonts，2026-12-19 获取。保留原字体，运行时选择字重。SIL OFL 1.1 见 [OFL.txt](../game/OFL.txt)。[Godot 引擎许可](../game/GodotLicense.txt) 和 [第三方声明](../game/GodotThirdParty.txt) 一起进入 APK。
- 开场远景 `game/summit.png` 由内置图像生成工具基于本项目原创文字描述生成。2026-12-19 生成一张，采用一张，未提供外部参考图。画面为夏日山谷、覆雪的山顶育种庭和背向观者的两位旅人。引擎叠加阴影、中文标题和交互按钮。该图单独登记，未将其列入 CC0 素材包。工具未返回单次费用或精确人工适配时长。
- 图标 `game/icon.svg`、按钮图形、地图、粒子和战斗预警以本项目代码绘制。使用的源文件摘要见 [inputs.sha256](../evidence/inputs.sha256)。

## Phase 1.1 探索与法术

- `game/tiles/Chest.png` 沿用 Pixel-Boy 和 AAA 的 Ninja Adventure 素材包，源文件为 [Items/Treasure/BigTreasureChest.png](https://github.com/MarioLDD/Kuroshiro-adventure/blob/0476a561d5e6da477d5d2de2e738f0595754adbb/Assets/NinjaAdventure/Items/Treasure/BigTreasureChest.png)，CC0。复制后逐字节比对一致，运行时选取开合帧。
- 火球、连雷、风刃、爆裂与预警由本项目绘制，见 [spell_art.gd](../game/spell_art.gd)。四段新增法术音效由 [spell_sound.py](../tools/spell_sound.py) 使用 NumPy 和 SciPy 合成，无外部采样。文件校验见 [本版输入摘要](../evidence/phase11/inputs.sha256)。

## Phase 2.0 公会与种园

四位新人物沿用首版 Pixel-Boy 和 AAA 的 Ninja Adventure 素材，CC0。原始素材位于 [Actor/Characters](https://github.com/MarioLDD/Kuroshiro-adventure/tree/0476a561d5e6da477d5d2de2e738f0595754adbb/Assets/NinjaAdventure/Actor/Characters)。弥朔选用 Princess，石遥选用 Villager3，陶茵选用 Woman，乌澈选用 BlueSamurai。[actors.ps1](../tools/actors.ps1) 按既有角色规则保留原像素，重排四方向行走、攻击、施术与倒地帧，复制同目录的头像。游戏界面另绘名字、血条与状态。公会、花圃、霜籽、机关、警告与踏雪效果用已有图集和游戏代码绘制。没有引入新的付费素材。见 [本轮输入摘要](../evidence/phase20/inputs.sha256)。

## Phase 2.1 界面与首领表现

行旅图使用既有的 CC0 自然和建筑图集，按实际地形绘制。旗帜、路线箭头、预警范围、破甲标记、公会动态及生命精力条为工程内绘制。人物头像、字体与音乐沿用前版授权。没有新增外部图片或音频。见 [本版源文件与素材校验](../evidence/phase21/inputs.sha256)。

## Phase 3.0 东境

沿用已登记的角色、房屋、自然、水面与音效，没有新增第三方下载或运行时生成服务。城镇街砖与灯笼、林中瀑布与风轮、井梯地砖与晶簇、沉钟和铁甲卫等由本项目新增的像素绘制脚本构成。图块与场景层见 `game/reach_tiles.gd`、`game/reach_sprites.gd`、`game/reach_art.gd`，摆放和道路见 `game/reach_land.gd`。角色和交互按钮沿用原有像素倍率与独立中文文字层。

## Phase 3.1 五系术典

本阶段沿用原有像素素材与声音。冰锥、地脉、延迟落雷、裂地熔爆、回锋和剑气等效果使用 `game/spell_art.gd` 绘制。新法书、折光兽由 `game/lore_art.gd` 原创绘制。术典中的冰、土图标、装备和熟练度标记由 `game/hud.gd` 与 `game/codex.gd` 绘制。无新增第三方美术依赖。

## Phase 3.2 小队委托

沿用既有角色、建筑、自然、音乐与音效。公会委托画片、风闻录、队员条与战斗标识由本项目在 game/chronicle.gd、hud.gd 和 landscape.gd 内绘制。没有引入新的第三方资产。

## Phase 4.0 行会商路

沿用既有图集、角色、音频与中文字体。行会商路的像素山景、商号标志、矿石、铜活字、术书、行粮与运输状态由本项目在 ledger_ui.gd 和 landscape.gd 中绘制。没有新增第三方素材依赖。


## 4.1 月弦遗歌

归灯台、逆水镜、风弦树、合唱席、镜魇及月返光轨均由项目内的 `game/echo_art.gd` 在游戏中绘制。商号货箱沿用本项目的绘制函数。两段短音 `game/audio/moon.wav`、`reprise.wav` 由 `python tools/moon_audio.py` 以正弦波叠加和包络合成，24 kHz、单声道，未使用采样库。本轮未引入额外素材包、字体或外部音源。既有素材继续遵守上述许可。
