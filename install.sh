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
gem sources --add https://mirrors.tuna.tsinghua.edu.cn/rubygems/ \
  --remove https://rubygems.org/ >/dev/null 2>&1 || true
if [ ! -f ~/.cargo/config.toml ]; then
  cp "$DOTFILES_DIR/cargo/config.toml" ~/.cargo/config.toml
fi
# 撤销旧脚本写入的强制 SSH 映射：没有 GitHub SSH key 时会导致所有 HTTPS clone 失败
git config --global --unset url."git@github.com:".insteadOf 2>/dev/null || true
# 用户级 pip 安装目录加入 PATH
USER_BIN="$(python3 -m site --user-base)/bin"
case ":$PATH:" in
  *":$USER_BIN:"*) ;;
  *) export PATH="$USER_BIN:$PATH" ;;
esac

brew_formula() {
  # 显式 --formula，避免旧版 Homebrew 检查同名 cask 时解析新格式 cask API 缓存报错
  brew install --formula "$@" || echo "[跳过] brew install $* 失败，可稍后重试"
}

brew_cask() {
  brew install --cask "$1" || echo "[跳过] $1 下载失败，可稍后重试：brew install --cask $1"
}

# GitHub Release 下载：直连优先，失败自动切国内可用镜像
download_github() {
  local url="$1" out="$2" mirror
  for mirror in "" "https://gh-proxy.com/" "https://ghproxy.net/"; do
    if curl -fL --connect-timeout 10 --retry 1 -m 90 -o "$out" "${mirror}${url}"; then
      return 0
    fi
  done
  return 1
}

# -----------------------------
# Z
# -----------------------------
brew_formula z

# -----------------------------
# NVIM（配置托管在独立的 lazy-nvim 仓库）
# -----------------------------
if [ -d ~/.config/nvim/.git ]; then
  git -C ~/.config/nvim pull --ff-only || echo "[跳过] lazy-nvim 更新失败"
else
  git clone git@github.com:joel-xiao/lazy-nvim.git ~/.config/nvim \
    || echo "[跳过] lazy-nvim 克隆失败（需 GitHub SSH key）"
fi
# blink.cmp Rust 模糊匹配（仅插件已安装时构建）
if [ -f ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml ]; then
  cargo build --release --manifest-path ~/.local/share/nvim/lazy/blink.cmp/Cargo.toml \
    || echo "[跳过] blink.cmp 构建失败"
fi
# Python Provider（用户级安装，避免 venv 随 Python 升级断链）
python3 -m pip install --user pynvim || echo "[跳过] pynvim 安装失败"
# Ruby
gem install neovim || echo "[跳过] neovim gem 安装失败"

# -----------------------------
# Ranger
# -----------------------------
# Homebrew 版 ranger 的 venv 会在 python 升级后断链，且新版依赖需源码编译 OpenSSL，改用 PyPI 纯 Python 包
python3 -m pip install --user ranger-fm || echo "[跳过] ranger-fm 安装失败，可稍后重试"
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
# 5. 特殊格式支持（Torrent；ePub 预览由上方 pandoc 负责，无需第三方 tap）
brew_formula transmission-cli

# 如果 brew xlsx2csv 可以安装成功的使用 brew 而非 pipx
brew_formula xlsx2csv
brew_formula pipx
pipx ensurepath
pipx install xlsx2csv || echo "[跳过] xlsx2csv 安装失败"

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
if [ ! -d /Applications/Rectangle.app ]; then
  echo "[兜底] 从 GitHub 镜像下载 Rectangle 官方 dmg 安装"
  if download_github \
    "https://github.com/rxhanson/Rectangle/releases/download/v2.0.7/Rectangle2.0.7.dmg" \
    /tmp/Rectangle2.0.7.dmg; then
    mkdir -p /tmp/rectangle-mnt
    if hdiutil attach -quiet -nobrowse -mountpoint /tmp/rectangle-mnt /tmp/Rectangle2.0.7.dmg; then
      cp -R /tmp/rectangle-mnt/Rectangle.app /Applications/ 2>/dev/null || true
      hdiutil detach -quiet /tmp/rectangle-mnt 2>/dev/null || true
    fi
  fi
fi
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
# TypeSwitch 按 App 自动切换输入法（第三方 cask 写死 Sonoma，直接装官方 Release）
# -----------------------------
TYPESWITCH_VERSION="0.10.3"
TYPESWITCH_SHA="7460509a721972804990fd0182b7b3d443bc9c5fc53a515b7a92084b8aa53204"
if [ ! -d /Applications/TypeSwitch.app ]; then
  download_github \
    "https://github.com/ygsgdbd/TypeSwitch/releases/download/v${TYPESWITCH_VERSION}/TypeSwitch-macOS-universal.zip" \
    /tmp/TypeSwitch-macOS-universal.zip \
    && echo "$TYPESWITCH_SHA  /tmp/TypeSwitch-macOS-universal.zip" | shasum -a 256 -c - \
    && unzip -oq /tmp/TypeSwitch-macOS-universal.zip -d /Applications \
    && xattr -dr com.apple.quarantine /Applications/TypeSwitch.app \
    || echo "[跳过] TypeSwitch 下载或安装失败，可稍后重试"
fi
mkdir -p ~/Library/Application\ Support/top.ygsgdbd.TypeSwitch
cp "$DOTFILES_DIR/typeswitch/app-rules.json" \
  ~/Library/Application\ Support/top.ygsgdbd.TypeSwitch/app-rules.json
cp "$DOTFILES_DIR/typeswitch/fallback-rule.json" \
  ~/Library/Application\ Support/top.ygsgdbd.TypeSwitch/fallback-rule.json

# -----------------------------
# Transmit macOS FTP/S3 文件传输客户端
# -----------------------------
brew_cask transmit

# -----------------------------
# HTTPie 命令行 HTTP 客户端（Intel Mac 无 Homebrew bottle，走 TUNA PyPI 镜像）
# -----------------------------
python3 -m pip install --user httpie || echo "[跳过] httpie 安装失败，可稍后重试"

# -----------------------------
# StackEdit 在线 Markdown 编辑器（无 macOS 原生安装包，打开网页版）
# -----------------------------
echo "打开 StackEdit 网页版：https://stackedit.io/app#"
open "https://stackedit.io/app#" || echo "[跳过] 无法打开浏览器"
