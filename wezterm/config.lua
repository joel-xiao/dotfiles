local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder and wezterm.config_builder() or {}

-- 判断平台：mac 主修饰键用 CMD，其余系统（Windows/Linux）统一用 CTRL
local is_windows = wezterm.target_triple:find("windows")
local is_mac = wezterm.target_triple:find("apple")
local leader = is_mac and "CMD" or "CTRL"

-- 默认终端
if is_windows then 
  config.default_prog = { 'pwsh.exe', '-NoLogo' }
end

-- 默认打开路径
config.default_cwd = is_windows and "H:/xiao" or "~/Documents/xiao/SZLY/Project"

-- 窗口和光标设置
config.native_macos_fullscreen_mode = false
config.default_cursor_style = "SteadyBar"
config.automatically_reload_config = true
config.window_close_confirmation = "NeverPrompt"
config.adjust_window_size_when_changing_font_size = false
config.window_decorations = "RESIZE"
config.check_for_updates = false
config.send_composed_key_when_left_alt_is_pressed = true
config.send_composed_key_when_right_alt_is_pressed = false
config.font_size = 13.5
config.font = wezterm.font("JetBrainsMono Nerd Font", { weight = "Bold" })
-- config.font = wezterm.font("JetBrains Mono", { weight = "Bold" })
-- config.font = wezterm.font("JetBrainsMonoNL Nerd Font Propo", { weight = "Bold" })
config.enable_tab_bar = false
config.window_padding = { left = 8, right = 8, top = 4, bottom = 4 }

-- OpenGL 是 WezTerm 运行 Kitty 图形协议（图片预览）的前提，WebGpu 不支持
config.front_end = "OpenGL"

-- 与 Neovim / Ghostty 共用 TokyoNight Moon，纯色背景避免 ranger 透出图片。
config.colors = {
  foreground = "#c8d3f5",
  background = "#222436",
  cursor_bg = "#c8d3f5",
  cursor_border = "#c8d3f5",
  cursor_fg = "#222436",
  selection_bg = "#2d3f76",
  selection_fg = "#c8d3f5",
  split = "#444a73",
  ansi = { "#1b1d2b", "#ff757f", "#c3e88d", "#ffc777", "#82aaff", "#c099ff", "#86e1fc", "#828bb8" },
  brights = { "#444a73", "#ff8d94", "#c7fb6d", "#ffd8ab", "#9ab8ff", "#caabff", "#b2ebff", "#c8d3f5" },
}
config.window_background_opacity = 1.0
config.text_background_opacity = 1.0

-- 超链接规则
config.hyperlink_rules = {
  { regex = "\\((\\w+://\\S+)\\)", format = "$1", highlight = 1 },
  { regex = "\\[(\\w+://\\S+)\\]", format = "$1", highlight = 1 },
  { regex = "\\{(\\w+://\\S+)\\}", format = "$1", highlight = 1 },
  { regex = "<(\\w+://\\S+)>", format = "$1", highlight = 1 },
  { regex = "[^(]\\b(\\w+://\\S+[)/a-zA-Z0-9-]+)", format = "$1", highlight = 1 },
  { regex = "\\b\\w+@[\\w-]+(\\.[\\w-]+)+\\b", format = "mailto:$0" },
}

-- 快捷键
config.keys = {
  -- 标签页
  { key = 't', mods = leader, action = act.SpawnTab "CurrentPaneDomain" },
  { key = '1', mods = leader, action = act.ActivateTab(0) },
  { key = '2', mods = leader, action = act.ActivateTab(1) },
  { key = '3', mods = leader, action = act.ActivateTab(2) },
  { key = '4', mods = leader, action = act.ActivateTab(3) },
  { key = '5', mods = leader, action = act.ActivateTab(4) },
  { key = '[', mods = leader.."|SHIFT", action = act.ActivateTabRelative(-1) },
  { key = ']', mods = leader.."|SHIFT", action = act.ActivateTabRelative(1) },

  -- 窗口管理
  { key = 'm', mods = leader, action = act.Hide },
  { key = 'w', mods = leader, action = act.CloseCurrentTab{ confirm = false } },

  -- 复制粘贴
  { key = 'c', mods = leader, action = act.CopyTo 'Clipboard' },
  { key = 'v', mods = leader, action = act.PasteFrom 'Clipboard' },

  -- 字体缩放
  { key = '=', mods = leader, action = act.IncreaseFontSize },
  { key = '-', mods = leader, action = act.DecreaseFontSize },
  { key = '0', mods = leader, action = act.ResetFontSize },

  -- 分屏操作
  { key = 'd', mods = leader.."|SHIFT", action = act.SplitHorizontal{ domain = 'CurrentPaneDomain' } },
  { key = 'd', mods = leader, action = act.SplitVertical{ domain = 'CurrentPaneDomain' } },

  -- Pane 切换
  { key = 'h', mods = leader.."|ALT", action = act.ActivatePaneDirection 'Left' },
  { key = 'j', mods = leader.."|ALT", action = act.ActivatePaneDirection 'Down' },
  { key = 'k', mods = leader.."|ALT", action = act.ActivatePaneDirection 'Up' },
  { key = 'l', mods = leader.."|ALT", action = act.ActivatePaneDirection 'Right' },

  -- Pane 调整大小（跨平台修复）
  { key = 'LeftArrow', mods = leader.."|SHIFT", action = act.AdjustPaneSize{ 'Left', 5 } },
  { key = 'RightArrow', mods = leader.."|SHIFT", action = act.AdjustPaneSize{ 'Right', 5 } },
  { key = 'UpArrow', mods = leader.."|SHIFT", action = act.AdjustPaneSize{ 'Up', 5 } },
  { key = 'DownArrow', mods = leader.."|SHIFT", action = act.AdjustPaneSize{ 'Down', 5 } },

  -- 搜索
  { key = 'f', mods = leader, action = act.Search{ CaseSensitiveString = '' } },

  -- 滚动历史（ALT 跨平台，mac 上即 Option）
  { key = 'UpArrow', mods = 'ALT', action = act.ScrollByPage(-0.5) },
  { key = 'DownArrow', mods = 'ALT', action = act.ScrollByPage(0.5) },
  { key = 'PageUp', mods = leader, action = act.ScrollByPage(-1) },
  { key = 'PageDown', mods = leader, action = act.ScrollByPage(1) },

  -- 会话管理 & 配置重载
  { key = 's', mods = leader.."|SHIFT", action = act.ShowLauncherArgs{ flags = 'FUZZY|WORKSPACES' } },
  { key = 'r', mods = leader.."|SHIFT", action = act.ReloadConfiguration },
}

-- mac 图片贴给终端 AI：Cmd+I 发送 Ctrl+V 字节给 TUI，保留 Cmd+V 文本粘贴
if is_mac then
  table.insert(config.keys, {
    key = 'i', mods = 'CMD',
    action = act.SendKey{ key = 'v', mods = 'CTRL' },
  })
end

-- 鼠标绑定
config.mouse_bindings = {
  { event = { Up = { streak = 1, button = 'Left' } }, mods = leader, action = act.OpenLinkAtMouseCursor },
  { event = { Up = { streak = 1, button = 'Right' } }, mods = leader, action = act.PasteFrom 'Clipboard' },
}

return config
