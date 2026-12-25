# Ranger 图片预览

`rc.conf` 使用 Kitty graphics protocol，Ghostty 与 WezTerm 同样支持该协议。
`plugins/ghostty_images.py` 在这两个终端中适配 Ranger 1.9.x：保留真实 TERM，
跳过旧版 Kitty 专属检查（`TERM` 必须含 `kitty`），直接传输 PNG，避免临时文件传输限制。
传输使用 q=2 禁止终端应答，不与 curses 争抢标准输入；C=1 保持光标位置。
在其它终端中保留 Ranger 原本的 Kitty 后端。当前不支持 tmux/screen 嵌套。

运行 Ranger 的 Python 需要安装 Pillow（1.9.x 依赖旧 API，使用 Pillow < 14）。
SVG/SVGZ 由 `scope.sh` 使用 ImageMagick 转为 PNG，再交给图片后端。
需要 `magick` 命令。`install.sh` 会安装依赖并链接配置、脚本和插件。

`scope.sh` 必须有执行权限（`chmod +x ranger/scope.sh`）。测试直接执行脚本，
与 Ranger 的调用方式一致。配置固定保留预览栏，防止异步加载时列宽收起。

本机配置修改后退出并重新启动 Ranger。无需修改终端的 TERM。

针对性验证（使用运行 Ranger 的 Python）：

```sh
python3 -m unittest discover -s ranger/tests -v
bash -n ranger/scope.sh install.sh
```

测试覆盖普通 PNG/JPEG、EXIF 旋转、SVG 转 PNG、含空格路径、Ghostty/WezTerm 直接传输、
终端像素尺寸缺失、其它终端后端及 tmux 拒绝提示。协议测试无需任何终端回复，
最终窗口显示效果需要在 Ghostty 或 WezTerm 中查看。
