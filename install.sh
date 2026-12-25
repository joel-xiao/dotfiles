#!/bin/bash
# dotfiles 安装脚本（适配国内网络）
# 在 dotfiles 根目录执行：./install.sh

set -u

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"

# -----------------------------
# 网络预检：剔除失效代理
# -----------------------------
# 本地代理（Clash / WorkBuddy 等）退出后环境变量会残留，导致 GitHub / ghcr 下载 SSL 失败
if [ -n "${HTTPS_PROXY:-${https_proxy:-}}" ]; then
  if ! curl -fL -m 8 -s -o /dev/null -r 0-100 \
    "https://github.com/Homebrew/homebrew-core/raw/HEAD/README.md"; then
    unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY all_proxy
    echo "[网络] 检测到失效代理，已清除代理变量，改用直连与国内镜像"
  fi
fi

# -----------------------------
# 国内镜像源
# -----------------------------
export HOMEBREW_API_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
export HOMEBREW_BOTTLE_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
export HOMEBREW_NO_AUTO_UPDATE=1
export PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"
if [ ! -f ~/.cargo/config.toml ]; then
  cp "$DOTFILES_DIR/cargo/config.toml" ~/.cargo/config.toml
fi
# 撤销旧脚本写入的强制 SSH 映射：没有 GitHub SSH key 时会导致所有 HTTPS clone 失败
git config --global --unset url."git@github.com:".insteadOf 2>/dev/null || true
# 用户级 bin （pip / npm --prefix）加入 PATH
for dir in "$(python3 -m site --user-base)/bin" "$HOME/.local/bin"; do
  case ":$PATH:" in
    *":$dir:"*) ;;
    *) export PATH="$dir:$PATH" ;;
  esac
done

brew_formula() {
  brew install "$@" || echo "[跳过] brew install $* 失败，可稍后重试"
}

brew_cask() {
  brew install --cask "$1" || echo "[跳过] $1 下载失败，可稍后重试：brew install --cask $1"
}

# -----------------------------
# zoxide（替代 rupa/z：同样用 z 跳目录，zi 交互选择）
# -----------------------------
brew_formula zoxide
if command -v zoxide >/dev/null 2>&1 && [ -f "$HOME/.z" ]; then
  zoxide import --from z --merge "$HOME/.z" >/dev/null 2>&1 \
    || echo "[跳过] 从 ~/.z 导入 zoxide 历史失败"
fi
ZSHRC="$HOME/.zshrc"
touch "$ZSHRC"
# 去掉旧 z.sh，避免和 zoxide 抢 z 命令
if grep -q 'profile.d/z.sh' "$ZSHRC" 2>/dev/null; then
  sed -i '' '/profile.d\/z.sh/d' "$ZSHRC"
fi
if ! grep -q 'zoxide init zsh' "$ZSHRC" 2>/dev/null; then
  printf '\n# zoxide\neval "$(zoxide init zsh)"\n' >> "$ZSHRC"
fi
if brew list --formula z >/dev/null 2>&1; then
  brew uninstall z || echo "[跳过] 卸载 rupa/z 失败"
fi

# -----------------------------
# NVIM（配置仓库：git@github.com:joel-xiao/lazy-nvim.git）
# 补全：lazy-nvim lua/plugins/cmp.lua（异步 LSP、精确排序、Vue 分区过滤）
# -----------------------------
NVIM_REPO="git@github.com:joel-xiao/lazy-nvim.git"
# LazyVim 依赖：编辑器本体与命令行工具（rg/fd/lazygit/tree-sitter 等）
brew_formula neovim lazygit tree-sitter ripgrep fd fzf bat
if [ -d ~/.config/nvim/.git ]; then
  git -C ~/.config/nvim pull --ff-only origin main || echo "[跳过] lazy-nvim 更新失败"
else
  git clone "$NVIM_REPO" ~/.config/nvim \
    || echo "[跳过] lazy-nvim 克隆失败（需 GitHub SSH key）"
fi
# 新机器首次使用：同步并安装插件（已有 lazy.nvim 时跳过）
if [ ! -d ~/.local/share/nvim/lazy/lazy.nvim ] && command -v nvim >/dev/null 2>&1; then
  nvim --headless "+Lazy! sync" +qa 2>/dev/null || echo "[跳过] Lazy sync 失败，可稍后在 nvim 内执行 :Lazy sync"
fi
# blink.cmp Rust 模糊匹配（仅插件已安装时构建）
if [ -f ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml ]; then
  cargo build --release --manifest-path ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml \
    || echo "[跳过] blink.cmp 构建失败"
fi
# Mason 工具（按配置启用语言：Lua / Shell / Python / TS / Vue）
if command -v nvim >/dev/null 2>&1; then
  nvim --headless "+MasonInstall lua-language-server stylua shellcheck shfmt ruff pyright vtsls vue-language-server" +qa \
    2>/dev/null || echo "[跳过] Mason 工具安装失败，可稍后在 nvim 内执行 :Mason"
fi
# Python Provider（用户级安装，避免 venv 随 Python 升级断链）
python3 -m pip install --user pynvim || echo "[跳过] pynvim 安装失败"
# 代码格式化：prettier（npm 用户级安装，nvim 内由 conform 调用）
if command -v npm >/dev/null 2>&1; then
  npm i -g --prefix ~/.local prettier || echo "[跳过] prettier 安装失败"
else
  echo "[跳过] 未找到 npm，无法安装 prettier"
fi

# -----------------------------
# Ranger + 文件预览依赖
# -----------------------------
# Intel macOS 属 Homebrew Tier 3，ranger 依赖的 openssl 无 bottle，改用 PyPI 纯 Python 包
python3 -m pip install --user ranger-fm "Pillow<14" || echo "[跳过] ranger-fm 安装失败，可稍后重试"
chmod +x "$DOTFILES_DIR/ranger/scope.sh"
# 配置与兼容插件一起部署，避免只装 ranger 却遗漏 Ghostty/WezTerm/SVG 支持。
mkdir -p "$HOME/.config/ranger/plugins"
ln -sfn "$DOTFILES_DIR/ranger/rc.conf" "$HOME/.config/ranger/rc.conf"
ln -sfn "$DOTFILES_DIR/ranger/scope.sh" "$HOME/.config/ranger/scope.sh"
ln -sfn "$DOTFILES_DIR/ranger/plugins/ghostty_images.py" "$HOME/.config/ranger/plugins/ghostty_images.py"
# 仅保留 scope.sh 主力命令：atool/7z 压缩包、poppler PDF、pandoc 文档、w3m HTML、
# exiftool/imagemagick 图片、mediainfo 音视频、highlight 文本高亮、jq JSON、xlsx2csv 表格
# macOS 自带 bsdtar/python3/file，无需重复安装
brew_formula atool p7zip poppler pandoc w3m exiftool imagemagick highlight jq mediainfo xlsx2csv

# -----------------------------
# Ghostty 终端配置
# -----------------------------
mkdir -p "$HOME/Library/Application Support/com.mitchellh.ghostty" ~/.config/ghostty
ln -sfn "$DOTFILES_DIR/ghostty/config.ghostty" "$HOME/Library/Application Support/com.mitchellh.ghostty/config.ghostty"
ln -sfn "$DOTFILES_DIR/ghostty/config.ghostty" ~/.config/ghostty/config.ghostty

# -----------------------------
# Rectangle macOS 窗口管理工具
# -----------------------------
brew_cask rectangle
if [ -d /Applications/Rectangle.app ]; then
  defaults import com.knollsoft.Rectangle "$DOTFILES_DIR/rectangle/com.knollsoft.Rectangle.plist"
fi

# -----------------------------
# Shottr macOS 截图与标注工具
# -----------------------------
brew_cask shottr
if [ -d /Applications/Shottr.app ]; then
  open -a Shottr
  sleep 1
  killall Shottr 2>/dev/null || true
  cp "$DOTFILES_DIR/shottr/cc.ffitch.shottr.plist" \
    ~/Library/Containers/cc.ffitch.shottr/Data/Library/Preferences/cc.ffitch.shottr.plist
fi

# -----------------------------
# Claude Code mac 快捷键（Cmd 系）
# -----------------------------
mkdir -p "$HOME/.claude"
cp "$DOTFILES_DIR/claude/keybindings.json" "$HOME/.claude/keybindings.json"

# -----------------------------
# TypeSwitch 按 App 自动切换输入法（官方 Release 最新版，第三方 cask 写死 Sonoma 不适用）
# -----------------------------
if [ ! -d /Applications/TypeSwitch.app ]; then
  ts_meta="$(curl -fsSL -m 20 https://api.github.com/repos/ygsgdbd/TypeSwitch/releases/latest)"
  ts_url="$(printf '%s' "$ts_meta" | python3 -c 'import sys,json; a=[x for x in json.load(sys.stdin)["assets"] if x["name"]=="TypeSwitch-macOS-universal.zip"][0]; print(a["browser_download_url"])' 2>/dev/null)"
  ts_sha="$(printf '%s' "$ts_meta" | python3 -c 'import sys,json; a=[x for x in json.load(sys.stdin)["assets"] if x["name"]=="TypeSwitch-macOS-universal.zip"][0]; print(a["digest"].split(":")[1])' 2>/dev/null)"
  if [ -n "$ts_url" ] && curl -fL --connect-timeout 10 -m 180 -o /tmp/TypeSwitch-macOS-universal.zip "$ts_url" \
    && [ -n "$ts_sha" ] && echo "$ts_sha  /tmp/TypeSwitch-macOS-universal.zip" | shasum -a 256 -c - \
    && unzip -oq /tmp/TypeSwitch-macOS-universal.zip -d /Applications \
    && xattr -dr com.apple.quarantine /Applications/TypeSwitch.app; then
    echo "[ok] TypeSwitch 已安装最新版"
  else
    echo "[跳过] TypeSwitch 下载或校验失败，可稍后重试"
  fi
fi
mkdir -p ~/Library/Application\ Support/top.ygsgdbd.TypeSwitch
cp "$DOTFILES_DIR/typeswitch/app-rules.json" \
  ~/Library/Application\ Support/top.ygsgdbd.TypeSwitch/app-rules.json
cp "$DOTFILES_DIR/typeswitch/fallback-rule.json" \
  ~/Library/Application\ Support/top.ygsgdbd.TypeSwitch/fallback-rule.json
# Ghostty/WezTerm 用「记住上次切换」；nvim 进出插入模式由 macism 切 ABC
# 开机启动 TypeSwitch（LaunchAgent + 登录项）
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$HOME/Library/LaunchAgents/top.ygsgdbd.TypeSwitch.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>top.ygsgdbd.TypeSwitch</string>
	<key>ProgramArguments</key>
	<array>
		<string>/Applications/TypeSwitch.app/Contents/MacOS/TypeSwitch</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<false/>
</dict>
</plist>
PLIST
launchctl bootout "gui/$(id -u)/top.ygsgdbd.TypeSwitch" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/top.ygsgdbd.TypeSwitch.plist" 2>/dev/null \
  || launchctl load -w "$HOME/Library/LaunchAgents/top.ygsgdbd.TypeSwitch.plist" 2>/dev/null || true
open -a TypeSwitch 2>/dev/null || true
osascript -e 'tell application "System Events" to if (not (exists login item "TypeSwitch")) then make login item at end with properties {path:"/Applications/TypeSwitch.app", hidden:true}' 2>/dev/null || true
# 卸掉 Input Source Pro，避免和 TypeSwitch 抢前台 App
rm -rf "/Applications/Input Source Pro.app"
brew uninstall --cask --force input-source-pro 2>/dev/null || true
# nvim 切输入法
if ! command -v macism >/dev/null 2>&1; then
  mkdir -p "$HOME/.local/bin"
  mac_arch="$(uname -m)"
  case "$mac_arch" in
    arm64) macism_bin="macism-arm64" ;;
    *) macism_bin="macism-x86_64" ;;
  esac
  if curl -fL --connect-timeout 10 -m 60 -o "$HOME/.local/bin/macism" \
    "https://github.com/laishulu/macism/releases/download/v3.1.1/${macism_bin}"; then
    chmod +x "$HOME/.local/bin/macism"
    echo "[ok] macism 已安装到 ~/.local/bin"
  else
    echo "[跳过] macism 下载失败"
  fi
fi

# -----------------------------
# Transmit macOS FTP/S3 文件传输客户端
# -----------------------------
brew_cask transmit

# -----------------------------
# HTTPie 命令行 HTTP 客户端（Intel Mac 无 Homebrew bottle，走 PyPI 官方包）
# -----------------------------
python3 -m pip install --user httpie || echo "[跳过] httpie 安装失败，可稍后重试"

# -----------------------------
# StackEdit 在线 Markdown 编辑器（无 macOS 原生安装包，打开网页版）
# -----------------------------
echo "打开 StackEdit 网页版：https://stackedit.io/app#"
open "https://stackedit.io/app#" || echo "[跳过] 无法打开浏览器"
