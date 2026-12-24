#!/bin/bash
# dotfiles 安装脚本（适配国内网络）
# 在 dotfiles 根目录执行：./install.sh

set -u

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"

# -----------------------------
# 国内镜像源
# -----------------------------
export HOMEBREW_API_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
export HOMEBREW_BOTTLE_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
export HOMEBREW_NO_AUTO_UPDATE=1
export PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"
gem sources --add https://mirrors.tuna.tsinghua.edu.cn/rubygems/ \
  --remove https://rubygems.org/ >/dev/null 2>&1 || true
if [ ! -f ~/.cargo/config.toml ]; then
  cp "$DOTFILES_DIR/cargo/config.toml" ~/.cargo/config.toml
fi
# git 走 SSH，绕开 https://github.com 的国内不稳定问题
git config --global url."git@github.com:".insteadOf "https://github.com/"

brew_formula() {
  brew install "$@" || echo "[跳过] brew install $* 失败，可稍后重试"
}

brew_cask() {
  brew install --cask "$1" || echo "[跳过] $1 下载失败（国内网络可能需要代理），可稍后重试：brew install --cask $1"
}

# -----------------------------
# Z
# -----------------------------
brew_formula z

# -----------------------------
# NVIM
# -----------------------------
# blink.cmp
cargo build --release --manifest-path ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml \
  || echo "[跳过] blink.cmp 构建失败"
# Python Provider
python3 -m venv ~/.venvs/myenv
source ~/.venvs/myenv/bin/activate
pip install pynvim || echo "[跳过] pynvim 安装失败"
deactivate
# Ruby
gem install neovim || echo "[跳过] neovim gem 安装失败"

# -----------------------------
# Ranger
# -----------------------------
brew_formula ranger
chmod +x "$DOTFILES_DIR/ranger/scope.sh"

# 显示图片相关预览工具（w3m 用于 HTML 预览，无需从 GitHub 源码编译）
brew_formula autoconf automake pkg-config imlib2 bdw-gc
# 1. 压缩包预览工具
brew_formula atool libarchive unrar p7zip
# 2. 文档预览工具（PDF/Office/HTML 等）
brew_formula poppler mupdf odt2txt pandoc w3m lynx catdoc djvulibre
# 3. 媒体与图片工具（图片处理、元数据查看）
brew_formula imagemagick exiftool mediainfo fonttools
# 4. 代码与文本处理工具（语法高亮、JSON 格式化）
brew_formula highlight bat pygments jq python3
# 5. 特殊格式支持（Torrent、ePub 缩略图）
brew_formula transmission-cli marianosimone/epub-thumbnailer/epub-thumbnailer

# 如果 brew xlsx2csv 可以安装成功的使用 brew 而非 pipx
brew_formula xlsx2csv
brew_formula pipx
pipx ensurepath
pipx install xlsx2csv || echo "[跳过] xlsx2csv 安装失败"

# -----------------------------
# Lunar macOS 系统的屏幕亮度 / 色温调节工具，支持根据环境光自动适配屏幕，也可手动精细化调整，适合需要优化屏幕显示效果的用户（如夜间护眼、匹配外接显示器等）。
# -----------------------------
brew_cask lunar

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
