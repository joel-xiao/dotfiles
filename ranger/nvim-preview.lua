-- Isolated, read-only renderer: reuse installed Neovim parsers and TokyoNight.
-- Ranger's ANSI reader supports indexed colors, not RGB escape sequences.
local ok = pcall(function()
  local data = vim.fn.stdpath("data")
  local theme = data .. "/lazy/tokyonight.nvim"
  assert(vim.fn.isdirectory(theme) == 1, "TokyoNight is not installed")
  vim.opt.runtimepath:prepend(theme)
  vim.opt.runtimepath:append(data .. "/lazy/nvim-treesitter/runtime")
  vim.opt.runtimepath:append(data .. "/lazy/nvim-treesitter")
  require("tokyonight").setup({ style = "moon" })
  vim.cmd.colorscheme("tokyonight")
  vim.o.tabstop = 4
  vim.o.modeline = false
  vim.o.swapfile = false
  vim.o.undofile = false
  vim.o.shadafile = "NONE"
  vim.cmd("silent noautocmd edit " .. vim.fn.fnameescape(assert(vim.env.RANGER_PREVIEW_FILE)))
  local ft = vim.filetype.match({ filename = vim.env.RANGER_PREVIEW_FILE, buf = 0 })
  vim.bo.filetype = ft or ""
  vim.cmd("syntax enable")
  vim.bo.syntax = ft or ""
  local parser_ok, parser = pcall(vim.treesitter.get_parser, 0)
  if parser_ok then
    pcall(function()
      vim.treesitter.start(0)
      parser:parse(true)
    end)
  end
  local colors, attrs = {}, {}
  local function indexed(rgb)
    if colors[rgb] then return colors[rgb] end
    local r, g, b = math.floor(rgb / 65536), math.floor(rgb / 256) % 256, rgb % 256
    local levels = { 0, 95, 135, 175, 215, 255 }
    local best, distance = 16, math.huge
    for i = 16, 255 do
      local rr, gg, bb
      if i < 232 then
        local n = i - 16
        rr, gg, bb = levels[math.floor(n / 36) + 1], levels[math.floor(n / 6) % 6 + 1], levels[n % 6 + 1]
      else
        rr = 8 + (i - 232) * 10
        gg, bb = rr, rr
      end
      local d = (r - rr)^2 + (g - gg)^2 + (b - bb)^2
      if d < distance then best, distance = i, d end
    end
    colors[rgb] = best
    return best
  end
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local function escape(group)
    if attrs[group] then return attrs[group] end
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    local seq = "\27[0;38;5;" .. indexed(hl.fg or normal.fg or 0xc8d3f5)
    if hl.bold then seq = seq .. ";1" end
    if hl.italic then seq = seq .. ";3" end
    attrs[group] = seq .. "m"
    return attrs[group]
  end
  local output = {}
  for row, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    local parts, previous = {}, nil
    for pos, char in line:gmatch("()([%z\1-\127\194-\244][\128-\191]*)") do
      local group = vim.fn.synIDattr(vim.fn.synID(row, pos, 1), "name")
      if parser_ok then
        local captures = vim.treesitter.get_captures_at_pos(0, row - 1, pos - 1)
        local priority = -1
        for _, capture in ipairs(captures) do
          local p = tonumber((capture.metadata or {}).priority) or 100
          if p >= priority then
            group, priority = "@" .. capture.capture .. "." .. capture.lang, p
          end
        end
      end
      if group == "" then group = "Normal" end
      local code = escape(group)
      if code ~= previous then parts[#parts + 1], previous = code, code end
      -- Never allow file content to inject terminal control sequences.
      if char == "\t" then
        parts[#parts + 1] = string.rep(" ", 4 - vim.fn.strdisplaywidth(line:sub(1, pos - 1)) % 4)
      elseif #char == 1 and (char:byte() < 32 or char:byte() == 127) then
        parts[#parts + 1] = "?"
      else
        parts[#parts + 1] = char
      end
    end
    output[#output + 1] = table.concat(parts) .. "\27[0m"
  end
  io.write(table.concat(output, "\n"), "\n")
end)
vim.cmd("cquit " .. (ok and "0" or "1"))
