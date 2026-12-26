# RC 复现步骤

仓库根目录运行。GODOT 为 4.5.1 stable 可执行文件绝对路径，Python 3.12 环境已安装 gateway/requirements.txt。所有存档测试只用历史样本或隔离副本。不要写入玩家目录。安装包按 [Android 构建](android.md)使用原签名。下列第一组不调用供应商。

```sh
"$GODOT" --headless --path game --import
python3 tools/check57.py --long
python3 -m unittest -v gateway.test_app gateway.check_phase20 gateway.check_phase21 \
  gateway.check_phase23 gateway.check_phase231 gateway.check_phase31 gateway.check_phase32 \
  gateway.check_phase40 gateway.test_usb56 gateway.test_rc57
"$GODOT" --headless --path game --script "$PWD/tools/balance57.gd" -- "$PWD/evidence/phase52/harbor51.sav"
```

## 录像与长测

需要图形环境和足够可用磁盘。每轮建空的输出目录，原始 AVI 可能超过 4 GB，请使用支持大文件的卷。示例为新旅程。旧档将 fresh 替换为历史样本的绝对路径，1950 改为 3720，输出目录另建 long。省略 fast 时按真实时间等待。使用 fast 的固定 30 fps 模式会加快计算，视频按 30 fps 播放。测试脚本实际使用的时钟见各自的 end frames 行。

```sh
dir="$PWD/tmp/57/begin"
mkdir -p "$dir"
"$GODOT" --resolution 768x432 --disable-vsync --fixed-fps 30 \
  --write-movie "$dir/journey.avi" --path game --script "$PWD/tools/capture57.gd" \
  -- fresh "$dir" 1950 fast >"$dir/play.log" 2>&1
python3 tools/movie57.py "$dir/journey.avi" 58500 --output "$dir/begin.mp4"
"$GODOT" --headless --path game --script "$PWD/tools/restore57.gd" -- "$(cat "$dir/location")"
```

- 每帧从 AVI 依次读取实际图像与双声道 PCM，再按指定帧数封装 H.264 / AAC，需 ffmpeg。旧档帧数 111600。首次采集开发中用流式脚本边录边转，仓库工具也可结束后转换。影片中的帧数由采样块、音轨、计时与解码共同复核。没有用静态补帧修复首轮。
- 首轮实时时钟记录直接使用 `--script tests/play57.gd`，不带 fast，空档和旧档分别 1950 与 3720 秒，旧档目录为 return。自动规划节流约 54 秒。复录使用继承这个驱动的 capture57.gd，在系统暂停画面刷新时强制绘制，自动规划节流 240 秒。驾驶策略来自 [play56.gd](../game/tests/play56.gd)，没有修改客户端。
- **付费边界**。只在有调用授权、服务器已有独立账号和限额时，通过私密进程环境向桌面脚本提供 MT_TEST_TOKEN 游戏令牌，在最后额外加 model。桌面隔离网关只监听 127.0.0.1:18155，服务端授权、费率与上限见[部署说明](gateway57.md)。restore57.gd 额外加 --live 会从副本发出最多四次真实请求，包含把两人位置移至相同场景的夹具。请勿将供应商凭据传入 Godot。
- 将三个目录放入 tmp/57，使用 `python3 tools/report57.py --db /path/to/dedicated-ledger.sqlite3 --out tmp/57/report`。仅用本次专有账本。按请求号对齐桌面运行，Android 独立账号名为 mobile，other 为未与两次桌面运行对齐的样本，需要人工复核。费率只适用于本轮实测时段。日志去除本机路径，凭据、一键配对码和服务器数据库均不发布。新世界随机编号、不同画面帧率及云端输出都可能导致不同选择。
- [Android 专项](phase57-report.md)使用真实安装包和 ARM64 模拟器。普通运行按[真机指南](quick57.md)即可，无需以上测试工具。
