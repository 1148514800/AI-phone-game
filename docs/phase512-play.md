# 四次盲玩与最终版录像

测试员只看 800 × 450 的实际游戏画面，用触摸坐标发命令。每次观察时模拟暂停，不访问游戏内部状态。最后一份输入是退出。两位熟手档试玩者分别知道要去森林找动物、到海边调查，没拿到目标名称、坐标或解法。四次均为独立智能体离线操作，没让真实玩家试玩。

| 体验 | 独立操作 | 观察数 | 最终版重放 |
| --- | --- | ---: | --- |
| [新旅程](phase512-fresh.md) | [候选版 393921f](../evidence/phase512/blind/pilgrim/) | 133 | [3:15 序章与暖道](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/Kiln512.mp4) |
| [成熟角色](phase512-mature.md) | [候选版 393921f](../evidence/phase512/blind/season/) | 148 | [4:12 兽王和术理](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/After512.mp4) |
| [鸣铃林](phase512-forest.md) | [冻结版 9c599e7](../evidence/phase512/blind/pilgrim2/) | 109 | [2:36 灰尾归巢](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/Forest512.mp4) |
| [海岸](phase512-coast.md) | [冻结版 9c599e7](../evidence/phase512/blind/season2/) | 67 | [1:10 漂来的家书](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/Coast512.mp4) |

左侧报告中的编号对应每轮盲玩的原始观察帧。右侧是同一批输入在冻结版重新运行的实际游戏画面，每秒取 10 帧，无声，省去观察期间停表的时间。新旅程重新开局，三个旧档均取自第 3289 代副本。输入文件坐标已换算到 1280 × 720。玩家的停留时间、遇敌和世界状态有差异时，请以盲玩原图为准。

- [新档回放](../evidence/phase512/replay/Kiln-actions.json)交回序章，强化剑，留下暖道记录，最后仍有 64 生命。没有依据录像把后半段的同伴站位、伤情和盲玩者的每一步划等号。
- [成熟回放](../evidence/phase512/replay/After-actions.json)仍学到地脉。回放观察编号 126（约 3 分 20 秒）处，月潭已改为提示棱镜到手，此后的同一按钮不再指向原来路线，因此后半段行程分开。另一个冻结版盲玩者在树洞亲自回访，印证了修复。
- [森林](../evidence/phase512/replay/Forest-actions.json)和[海岸](../evidence/phase512/replay/Coast-actions.json)回放最终均与独立观察一致，分别记下留迁徙道和校准夜航灯。没有为了拍摄使用控制台补装备或清怪。

另有一段[连续自动操作录像](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/Journey512.mp4)，从另一份第 2804 代成熟存档启动。按实际时钟连续运行 465.028 秒，共 1,519 项控制器动作，行走距离 642.2，47 次战斗输入。保留 [2,790 帧原始时间戳及检查记录](../evidence/phase512/film/)，最长采样间隔 216 毫秒。视频 960 × 540，平均每秒采样 6 帧，原速、无声。采样率和渲染帧率是两个指标。121 分钟稳定性测试单独记录逐帧指标，没有全程视频，自动触控路线不能衡量两小时内容是否有趣。

重放入口为 [strip512.py](../tools/strip512.py)，在安装 pywin32 的 Windows 中依次传入 Godot GUI 可执行文件、已导入的离线游戏副本、新输出目录和盲玩编号。每次只读取对应编号的 JSON 命令。若要运行连续路线，使用 [background511.py](../tools/background511.py) 的 film 或 journey 选项，离线，独立隐藏桌面。
