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

## Neovim 代码预览与配色

文本预览通过 `nvim-preview.lua` 调用本机 Neovim，复用已安装的 Treesitter
解析器、查询和 TokyoNight Moon 主题；没有解析器时使用 Neovim syntax。
不启动完整 LazyVim、LSP 或用户自动命令，不执行项目配置，不改写文件。
主题需要位于标准 Neovim 数据目录的 `lazy/tokyonight.nvim`。
预览使用独立的 Moon 配置；以后修改个人 Neovim 主题或自定义 highlight 时，
需要同步此脚本。它不是完整编辑器 UI，也不包含 LSP 语义着色。

ranger 1.9.x 的 ANSI 解析仅支持 256 色，因此 RGB 会映射为最接近的 256 色。
JSON、HTML 直接显示源码；超过 256KiB 或渲染失败时回退为原文。
预览按完整文件缓存，每次未命中缓存需启动一个精简 Neovim 进程。

`e` / `E` / `F4` 使用真实 Neovim 编辑当前文本文件，载入完整个人配置。
`:wq` 保存退出、`:q` 退出后回到 ranger。右侧预览栏仍然是只读的，
并未嵌入可交互的 Neovim。目录列表、选中行、边框和状态栏使用
`colorschemes/tokyonight.py` 的统一 Moon 色系。

修改后需退出并重新启动 ranger，以加载配色并清除旧预览缓存。

## 统一背景与界面

Ghostty、WezTerm 和 Neovim 使用 TokyoNight Moon：背景 `#222436`，
前景 `#c8d3f5`。ranger 的默认背景直接继承终端；其目录、图标、选中行
和状态栏改用共享的 ANSI 16 色调色板，避免旧的固定色号偏色。
WezTerm 改用不透明纯色背景，不再叠加沙漠图片。终端保留少量内边距。
这些终端配色也会应用于 shell 和其它使用默认终端颜色的程序。

`plugins/moon_icons.py` 为目录及常见文件类型显示 Nerd Font 图标，
沿用当前的 JetBrainsMono Nerd Font，不调用外部工具。
`default_linemode moon_icons` 启用该显示方式；临时恢复无图标列表可执行
`:linemode filename`。状态栏保留文件信息，隐藏剩余磁盘空间等冗余信息。

退出 ranger 后，在 Ghostty 按 `Cmd+Shift+R`，在 WezTerm 按 `Cmd+Shift+R`
重新加载终端配置，再启动 ranger。Neovim 沿用独立 `lazy-nvim` 仓库
中的原有主题与界面设置，不覆盖其高亮或组件样式。
