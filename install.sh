#!/bin/bash
# dotfiles 一键装机脚本（macOS，适配国内网络）
# 面向全新机器：只负责安装与部署，重复执行安全（幂等），不做任何卸载/清理动作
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

# -----------------------------
# Homebrew 本体
# -----------------------------
if ! command -v brew >/dev/null 2>&1; then
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    echo "[安装] 未检测到 Homebrew，开始安装"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
      || echo "[跳过] Homebrew 安装失败，请手动安装后重跑"
    [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
    [ -x /usr/local/bin/brew ] && eval "$(/usr/local/bin/brew shellenv)"
  fi
fi

brew_formula() {
  brew install "$@" || echo "[跳过] brew install $* 失败，可稍后重试"
}

brew_cask() {
  brew install --cask "$1" || echo "[跳过] $1 下载失败，可稍后重试：brew install --cask $1"
}

# 软链部署：仓库是唯一真源，本机与仓库始终同一份文件
link_file() {
  local src="$1" dst="$2"
  [ -e "$src" ] || { echo "[跳过] 源文件不存在：$src"; return; }
  mkdir -p "$(dirname "$dst")"
  ln -sfn "$src" "$dst"
}

# 用户级 bin（pip --user / npm --prefix）加入 PATH
for dir in "$(python3 -m site --user-base 2>/dev/null)/bin" "$HOME/.local/bin"; do
  case ":$PATH:" in
    *":$dir:"*) ;;
    *) export PATH="$dir:$PATH" ;;
  esac
done

if [ ! -f ~/.cargo/config.toml ]; then
  mkdir -p ~/.cargo
  cp "$DOTFILES_DIR/cargo/config.toml" ~/.cargo/config.toml
fi

# -----------------------------
# 命令行基础工具
# -----------------------------
# 终端与 shell：starship/zoxide 提示符与跳目录，zsh 插件，fastfetch 系统信息
# 编辑器依赖：neovim/lazygit/ripgrep/fd/fzf/bat/tree-sitter，rust 用于构建 blink.cmp
# ranger 预览依赖：atool/p7zip 压缩包、poppler PDF、pandoc 文档、w3m HTML、
#   exiftool/imagemagick 图片、mediainfo 音视频、highlight 文本、jq JSON（bsdtar/file 系统自带）
# rbenv：版本管理，zshrc 里懒加载
brew_formula git zsh-autosuggestions zsh-syntax-highlighting starship zoxide fastfetch rbenv \
  neovim lazygit tree-sitter ripgrep fd fzf bat \
  atool p7zip poppler pandoc w3m exiftool imagemagick highlight jq mediainfo

# Rust 工具链：仅用于构建 blink.cmp，已有 cargo（rustup 等）则跳过，避免重复安装
if ! command -v cargo >/dev/null 2>&1; then
  brew_formula rust
fi

# -----------------------------
# 图形界面应用
# -----------------------------
# 终端：Ghostty 主力，WezTerm 备用（Windows/Linux 与旧配置兼容）
brew_cask ghostty
brew_cask wezterm
# 窗口管理
brew_cask rectangle
# 截图与标注（Cmd 系快捷键，配合 imgask 流程）
brew_cask shottr
# FTP/S3 传输
brew_cask transmit

# -----------------------------
# zsh 配置
# -----------------------------
link_file "$DOTFILES_DIR/zsh/zshrc" "$HOME/.zshrc"

# -----------------------------
# Ghostty 终端配置
# -----------------------------
link_file "$DOTFILES_DIR/ghostty/config.ghostty" "$HOME/Library/Application Support/com.mitchellh.ghostty/config.ghostty"
link_file "$DOTFILES_DIR/ghostty/config.ghostty" "$HOME/.config/ghostty/config.ghostty"

# -----------------------------
# WezTerm 终端配置
# -----------------------------
for f in config.lua events.lua themes.lua wezterm.lua dark-desert.jpg; do
  link_file "$DOTFILES_DIR/wezterm/$f" "$HOME/.config/wezterm/$f"
done

# -----------------------------
# starship 提示符配置
# -----------------------------
link_file "$DOTFILES_DIR/starship/starship.toml" "$HOME/.config/starship.toml"

# -----------------------------
# fastfetch 系统信息配置
# -----------------------------
link_file "$DOTFILES_DIR/fastfetch/config.jsonc" "$HOME/.config/fastfetch/config.jsonc"
link_file "$DOTFILES_DIR/fastfetch/goku.png" "$HOME/.config/fastfetch/goku.png"

# -----------------------------
# Neovim（配置仓库：git@github.com:joel-xiao/lazy-nvim.git）
# 补全层：lazy-nvim lua/plugins/cmp.lua（异步 LSP、精确排序、Vue 分区过滤）
# -----------------------------
NVIM_REPO_SSH="git@github.com:joel-xiao/lazy-nvim.git"
NVIM_REPO_HTTPS="https://github.com/joel-xiao/lazy-nvim.git"
if [ ! -d ~/.config/nvim/.git ]; then
  git clone "$NVIM_REPO_SSH" ~/.config/nvim \
    || git clone "$NVIM_REPO_HTTPS" ~/.config/nvim \
    || echo "[跳过] lazy-nvim 克隆失败（检查网络 / SSH key）"
fi
if command -v nvim >/dev/null 2>&1; then
  # 首次装机：同步并安装全部插件
  if [ ! -d ~/.local/share/nvim/lazy/lazy.nvim ]; then
    nvim --headless "+Lazy! sync" +qa 2>/dev/null \
      || echo "[跳过] Lazy sync 失败，可稍后在 nvim 内执行 :Lazy sync"
  fi
  # blink.cmp 的 Rust 模糊匹配模块
  if [ -f ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml ] && command -v cargo >/dev/null 2>&1; then
    cargo build --release --manifest-path ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml \
      || echo "[跳过] blink.cmp 构建失败"
  fi
  # Mason 语言工具（Lua / Shell / Python / TS / Vue）
  nvim --headless "+MasonInstall lua-language-server stylua shellcheck shfmt ruff pyright vtsls vue-language-server" +qa \
    2>/dev/null || echo "[跳过] Mason 工具安装失败，可稍后在 nvim 内执行 :Mason"
fi

# -----------------------------
# Python 用户级依赖
# -----------------------------
# pynvim: Neovim Python provider（用户级避免 venv 随 Python 升级断链）
# ranger-fm + Pillow: 文件管理器与终端图片预览
# httpie: 命令行 HTTP 客户端
# xlsx2csv: 表格预览（ranger scope.sh 调用）
python3 -m pip install --user pynvim ranger-fm "Pillow<14" httpie xlsx2csv \
  || echo "[跳过] Python 用户级依赖安装失败，可稍后重试"

# 代码格式化：prettier（npm 用户级安装，nvim 内由 conform 调用）
if command -v npm >/dev/null 2>&1; then
  npm i -g --prefix ~/.local prettier || echo "[跳过] prettier 安装失败"
else
  echo "[跳过] 未找到 npm，无法安装 prettier（装好 Node 后重跑本脚本）"
fi

# -----------------------------
# Ranger 配置与图片预览兼容插件
# -----------------------------
chmod +x "$DOTFILES_DIR/ranger/scope.sh"
link_file "$DOTFILES_DIR/ranger/rc.conf" "$HOME/.config/ranger/rc.conf"
link_file "$DOTFILES_DIR/ranger/scope.sh" "$HOME/.config/ranger/scope.sh"
link_file "$DOTFILES_DIR/ranger/nvim-preview.lua" "$HOME/.config/ranger/nvim-preview.lua"
link_file "$DOTFILES_DIR/ranger/colorschemes/tokyonight.py" "$HOME/.config/ranger/colorschemes/tokyonight.py"
link_file "$DOTFILES_DIR/ranger/rifle.conf" "$HOME/.config/ranger/rifle.conf"
link_file "$DOTFILES_DIR/ranger/plugins/ghostty_images.py" "$HOME/.config/ranger/plugins/ghostty_images.py"
link_file "$DOTFILES_DIR/ranger/plugins/moon_icons.py" "$HOME/.config/ranger/plugins/moon_icons.py"

# -----------------------------
# 终端 AI 工具（官方安装器，不走 brew：cask/formula 在 Intel Mac 上分别有沙盒与无 bottle 问题）
# -----------------------------
# Claude Code -> ~/.local/bin/claude
if ! command -v claude >/dev/null 2>&1; then
  curl -fsSL https://claude.ai/install.sh | bash || echo "[跳过] Claude Code 安装失败"
fi
# OpenCode v2 -> ~/.opencode/bin/opencode
if ! command -v opencode >/dev/null 2>&1; then
  curl -fsSL https://opencode.ai/install | bash || echo "[跳过] OpenCode 安装失败"
fi
link_file "$DOTFILES_DIR/opencode/opencode.json" "$HOME/.config/opencode/opencode.json"
link_file "$DOTFILES_DIR/claude/keybindings.json" "$HOME/.claude/keybindings.json"

# -----------------------------
# Rectangle 窗口管理快捷键
# -----------------------------
if [ -d /Applications/Rectangle.app ]; then
  defaults import com.knollsoft.Rectangle "$DOTFILES_DIR/rectangle/com.knollsoft.Rectangle.plist"
fi

# -----------------------------
# Shottr 截图工具配置（Cmd+Shift+A 区域 / Cmd+Shift+1 全屏 / Cmd+Shift+L OCR）
# -----------------------------
if [ -d /Applications/Shottr.app ]; then
  open -a Shottr
  sleep 1
  killall Shottr 2>/dev/null || true
  mkdir -p ~/Library/Containers/cc.ffitch.shottr/Data/Library/Preferences
  cp "$DOTFILES_DIR/shottr/cc.ffitch.shottr.plist" \
    ~/Library/Containers/cc.ffitch.shottr/Data/Library/Preferences/cc.ffitch.shottr.plist
fi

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
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/top.ygsgdbd.TypeSwitch.plist" 2>/dev/null \
  || launchctl load -w "$HOME/Library/LaunchAgents/top.ygsgdbd.TypeSwitch.plist" 2>/dev/null || true
open -a TypeSwitch 2>/dev/null || true
osascript -e 'tell application "System Events" to if (not (exists login item "TypeSwitch")) then make login item at end with properties {path:"/Applications/TypeSwitch.app", hidden:true}' 2>/dev/null || true

# nvim 进出插入模式切输入法用（im-select.nvim 调用 macism）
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
# 收尾
# -----------------------------
echo
echo "装机完成。还需手动做两件事："
echo "  1. 密钥/环境变量放进 ~/.config/secrets/env（chmod 600），zshrc 会自动加载"
echo "  2. 完全退出并重开终端（Ghostty/WezTerm 的标签栏与键位需要重启才生效）"
echo "StackEdit 网页版（可选）：https://stackedit.io/app#"
