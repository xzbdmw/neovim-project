local uv = vim.loop
local M = {}

M.datapath = vim.fn.stdpath("data") -- directory
M.projectpath = M.datapath .. "/neovim-project" -- directory
M.historyfile = M.projectpath .. "/history" -- file
M.sessionspath = M.datapath .. "/neovim-sessions" --directory
M.homedir = nil
M.dir_pretty = nil -- directory of current project (respects user defined symlinks in config)

function M.init()
  M.datapath = vim.fn.expand(require("neovim-project.config").options.datapath)
  M.projectpath = M.datapath .. "/neovim-project" -- directory
  M.historyfile = M.projectpath .. "/history" -- file
  M.sessionspath = M.datapath .. "/neovim-sessions" --directory
  M.homedir = vim.fn.expand("~")
end

M.dir_matches_project = function(dir)
  local dir_resolved = dir or M.resolve(M.cwd())
  -- Check if current working directory mathch project patterns
  local projects = M.get_all_projects()
  for _, path in ipairs(projects) do
    if M.resolve(path) == dir_resolved then
      M.dir_pretty = M.short_path(path) -- store path with user defined symlinks
      return true
    end
  end
  return false
end

M.get_all_projects = function()
  -- Get all existing projects from patterns
  local projects = {}
  local patterns = require("neovim-project.config").options.projects
  for _, pattern in ipairs(patterns) do
    local tbl = vim.fn.glob(pattern, true, true, true)
    for _, path in ipairs(tbl) do
      if vim.fn.isdirectory(path) == 1 then
        table.insert(projects, M.short_path(path))
      end
    end
  end
  return projects
end

M.short_path = function(path)
  -- Reduce file name to be relative to the home directory, if possible.
  path = M.resolve(path)
  return vim.fn.fnamemodify(path, ":~")
end

M.cwd = function()
  -- Get current working directory in short form
  return M.short_path(uv.cwd())
end

M.create_scaffolding = function(callback)
  -- Create directories
  if callback ~= nil then -- async
    uv.fs_mkdir(M.projectpath, 448, callback)
  else -- sync
    uv.fs_mkdir(M.projectpath, 448)
  end
end

M.resolve = function(filename)
  -- Replace symlink with real path
  filename = vim.fn.expand(filename)
  return vim.fn.resolve(filename)
end

M.delete_duplicates = function(tbl)
  -- Remove duplicates from table, preserving order
  local cache_dict = {}
  for _, v in ipairs(tbl) do
    if cache_dict[v] == nil then
      cache_dict[v] = 1
    else
      cache_dict[v] = cache_dict[v] + 1
    end
  end

  local res = {}
  for _, v in ipairs(tbl) do
    if cache_dict[v] == 1 then
      table.insert(res, v)
    else
      cache_dict[v] = cache_dict[v] - 1
    end
  end
  return res
end

M.fix_symlinks_for_history = function(dirs)
  -- Replace paths with paths from `projects` option
  local projects = M.get_all_projects()
  for i, dir in ipairs(dirs) do
    for _, path in ipairs(projects) do
      if M.resolve(path) == M.resolve(dir) then
        dirs[i] = path
        break
      end
    end
  end
  -- remove duplicates
  return M.delete_duplicates(dirs)
end
local MO = {}
---The file system path separator for the current platform.
MO.path_separator = "/"
MO.is_windows = vim.fn.has("win32") == 1 or vim.fn.has("win32unix") == 1
if MO.is_windows == true then
  MO.path_separator = "\\"
end

---Split string into a table of strings using a separator.
---@param inputString string The string to split.
---@param sep string The separator to use.
---@return table table A table of strings.
MO.split = function(inputString, sep)
  local fields = {}

  local pattern = string.format("([^%s]+)", sep)
  local _ = string.gsub(inputString, pattern, function(c)
    fields[#fields + 1] = c
  end)

  return fields
end

---Joins arbitrary number of paths together.
---@param ... string The paths to join.
---@return string
MO.path_join = function(...)
  local args = { ... }
  if #args == 0 then
    return ""
  end

  local all_parts = {}
  if type(args[1]) == "string" and args[1]:sub(1, 1) == MO.path_separator then
    all_parts[1] = ""
  end

  for _, arg in ipairs(args) do
    arg_parts = MO.split(arg, MO.path_separator)
    vim.list_extend(all_parts, arg_parts)
  end
  return table.concat(all_parts, MO.path_separator)
end

local projects = {
  "~/.local/share/nvim/lazy/aerial.nvim",
  "~/.local/share/nvim/lazy/arrow.nvim",
  "~/.local/share/nvim/lazy/bigfile.nvim",
  "~/.local/share/nvim/lazy/blame.nvim",
  "~/.local/share/nvim/lazy/bufferline.nvim",
  "~/.local/share/nvim/lazy/catppuccin",
  "~/.local/share/nvim/lazy/cmp-buffer",
  "~/.local/share/nvim/lazy/cmp-cmdline",
  "~/.local/share/nvim/lazy/cmp-nvim-lsp",
  "~/.local/share/nvim/lazy/cmp-path",
  "~/.local/share/nvim/lazy/cmp_luasnip",
  "~/.local/share/nvim/lazy/coc.nvim",
  "~/.local/share/nvim/lazy/code_runner.nvim",
  "~/.local/share/nvim/lazy/Comment.nvim",
  "~/.local/share/nvim/lazy/conform.nvim",
  "~/.local/share/nvim/lazy/copilot-cmp",
  "~/.local/share/nvim/lazy/copilot.lua",
  "~/.local/share/nvim/lazy/dashboard-nvim",
  "~/.local/share/nvim/lazy/diffview.nvim",
  "~/.local/share/nvim/lazy/dressing.nvim",
  "~/.local/share/nvim/lazy/dropbar.nvim",
  "~/.local/share/nvim/lazy/flash.nvim",
  "~/.local/share/nvim/lazy/flit.nvim",
  "~/.local/share/nvim/lazy/friendly-snippets",
  "~/.local/share/nvim/lazy/fzf-lua",
  "~/.local/share/nvim/lazy/gitsigns.nvim",
  "~/.local/share/nvim/lazy/glance.nvim",
  "~/.local/share/nvim/lazy/guess-indent.nvim",
  "~/.local/share/nvim/lazy/highlight-undo.nvim",
  "~/.local/share/nvim/lazy/hlchunk.nvim",
  "~/.local/share/nvim/lazy/hydra.nvim",
  "~/.local/share/nvim/lazy/inc-rename.nvim",
  "~/.local/share/nvim/lazy/incline.nvim",
  "~/.local/share/nvim/lazy/indent-blankline.nvim",
  "~/.local/share/nvim/lazy/lazy.nvim",
  "~/.local/share/nvim/lazy/LazyVim",
  "~/.local/share/nvim/lazy/leap.nvim",
  "~/.local/share/nvim/lazy/legendary.nvim",
  "~/.local/share/nvim/lazy/lspkind.nvim",
  "~/.local/share/nvim/lazy/lspsaga.nvim",
  "~/.local/share/nvim/lazy/lualine.nvim",
  "~/.local/share/nvim/lazy/LuaSnip",
  "~/.local/share/nvim/lazy/lush.nvim",
  "~/.local/share/nvim/lazy/mason-lspconfig.nvim",
  "~/.local/share/nvim/lazy/mason.nvim",
  "~/.local/share/nvim/lazy/mini.ai",
  "~/.local/share/nvim/lazy/mini.bufremove",
  "~/.local/share/nvim/lazy/mini.comment",
  "~/.local/share/nvim/lazy/mini.completion",
  "~/.local/share/nvim/lazy/mini.diff",
  "~/.local/share/nvim/lazy/mini.indentscope",
  "~/.local/share/nvim/lazy/mini.jump",
  "~/.local/share/nvim/lazy/mini.map",
  "~/.local/share/nvim/lazy/mini.nvim",
  "~/.local/share/nvim/lazy/mini.pairs",
  "~/.local/share/nvim/lazy/mini.surround",
  "~/.local/share/nvim/lazy/multicursors.nvim",
  "~/.local/share/nvim/lazy/neo-tree.nvim",
  "~/.local/share/nvim/lazy/neoconf.nvim",
  "~/.local/share/nvim/lazy/neodev.nvim",
  "~/.local/share/nvim/lazy/neovim-project",
  "~/.local/share/nvim/lazy/neovim-session-manager",
  "~/.local/share/nvim/lazy/nightfox.nvim",
  "~/.local/share/nvim/lazy/no-neck-pain.nvim",
  "~/.local/share/nvim/lazy/noice.nvim",
  "~/.local/share/nvim/lazy/nui-components.nvim",
  "~/.local/share/nvim/lazy/nui.nvim",
  "~/.local/share/nvim/lazy/nvim-autopairs",
  "~/.local/share/nvim/lazy/nvim-bufdel",
  "~/.local/share/nvim/lazy/nvim-cmp",
  "~/.local/share/nvim/lazy/nvim-colorizer.lua",
  "~/.local/share/nvim/lazy/nvim-fundo",
  "~/.local/share/nvim/lazy/nvim-lint",
  "~/.local/share/nvim/lazy/nvim-lspconfig",
  "~/.local/share/nvim/lazy/nvim-notify",
  "~/.local/share/nvim/lazy/nvim-spectre",
  "~/.local/share/nvim/lazy/nvim-spider",
  "~/.local/share/nvim/lazy/nvim-tree.lua",
  "~/.local/share/nvim/lazy/nvim-treesitter",
  "~/.local/share/nvim/lazy/nvim-treesitter-context",
  "~/.local/share/nvim/lazy/nvim-treesitter-textobjects",
  "~/.local/share/nvim/lazy/nvim-ts-autotag",
  "~/.local/share/nvim/lazy/nvim-ts-context-commentstring",
  "~/.local/share/nvim/lazy/nvim-ufo",
  "~/.local/share/nvim/lazy/nvim-web-devicons",
  "~/.local/share/nvim/lazy/oil.nvim",
  "~/.local/share/nvim/lazy/persistence.nvim",
  "~/.local/share/nvim/lazy/plenary.nvim",
  "~/.local/share/nvim/lazy/profile.nvim",
  "~/.local/share/nvim/lazy/project.nvim",
  "~/.local/share/nvim/lazy/promise-async",
  "~/.local/share/nvim/lazy/rainbow-delimiters.nvim",
  "~/.local/share/nvim/lazy/refactoring.nvim",
  "~/.local/share/nvim/lazy/rustaceanvim",
  "~/.local/share/nvim/lazy/satellite.nvim",
  "~/.local/share/nvim/lazy/scrollEOF.nvim",
  "~/.local/share/nvim/lazy/sentiment.nvim",
  "~/.local/share/nvim/lazy/smart-open.nvim",
  "~/.local/share/nvim/lazy/smart-splits.nvim",
  "~/.local/share/nvim/lazy/sqlite.lua",
  "~/.local/share/nvim/lazy/telescope-file-browser.nvim",
  "~/.local/share/nvim/lazy/telescope-fzf-native.nvim",
  "~/.local/share/nvim/lazy/telescope-undo.nvim",
  "~/.local/share/nvim/lazy/telescope-zf-native.nvim",
  "~/.local/share/nvim/lazy/telescope.nvim",
  "~/.local/share/nvim/lazy/todo-comments.nvim",
  "~/.local/share/nvim/lazy/toggleterm.nvim",
  "~/.local/share/nvim/lazy/tokyonight.nvim",
  "~/.local/share/nvim/lazy/neo-tree.nvim",
  "~/.local/share/nvim/lazy/neoconf.nvim",
  "~/.local/share/nvim/lazy/neodev.nvim",
  "~/.local/share/nvim/lazy/neovim-project",
  "~/.local/share/nvim/lazy/neovim-session-manager",
  "~/.local/share/nvim/lazy/nightfox.nvim",
  "~/.local/share/nvim/lazy/no-neck-pain.nvim",
  "~/.local/share/nvim/lazy/noice.nvim",
  "~/.local/share/nvim/lazy/nui-components.nvim",
  "~/.local/share/nvim/lazy/nui.nvim",
  "~/.local/share/nvim/lazy/nvim-autopairs",
  "~/.local/share/nvim/lazy/nvim-bufdel",
  "~/.local/share/nvim/lazy/nvim-cmp",
  "~/.local/share/nvim/lazy/nvim-colorizer.lua",
  "~/.local/share/nvim/lazy/nvim-fundo",
  "~/.local/share/nvim/lazy/nvim-lint",
  "~/.local/share/nvim/lazy/nvim-lspconfig",
  "~/.local/share/nvim/lazy/nvim-notify",
  "~/.local/share/nvim/lazy/nvim-spectre",
  "~/.local/share/nvim/lazy/nvim-spider",
  "~/.local/share/nvim/lazy/nvim-tree.lua",
  "~/.local/share/nvim/lazy/nvim-treesitter",
  "~/.local/share/nvim/lazy/nvim-treesitter-context",
  "~/.local/share/nvim/lazy/nvim-treesitter-textobjects",
  "~/.local/share/nvim/lazy/nvim-ts-autotag",
  "~/.local/share/nvim/lazy/nvim-ts-context-commentstring",
  "~/.local/share/nvim/lazy/nvim-ufo",
  "~/.local/share/nvim/lazy/nvim-web-devicons",
  "~/.local/share/nvim/lazy/oil.nvim",
  "~/.local/share/nvim/lazy/persistence.nvim",
  "~/.local/share/nvim/lazy/plenary.nvim",
  "~/.local/share/nvim/lazy/profile.nvim",
  "~/.local/share/nvim/lazy/project.nvim",
  "~/.local/share/nvim/lazy/promise-async",
  "~/.local/share/nvim/lazy/rainbow-delimiters.nvim",
  "~/.local/share/nvim/lazy/refactoring.nvim",
  "~/.local/share/nvim/lazy/rustaceanvim",
  "~/.local/share/nvim/lazy/satellite.nvim",
  "~/.local/share/nvim/lazy/scrollEOF.nvim",
  "~/.local/share/nvim/lazy/sentiment.nvim",
  "~/.local/share/nvim/lazy/smart-open.nvim",
  "~/.local/share/nvim/lazy/smart-splits.nvim",
  "~/.local/share/nvim/lazy/sqlite.lua",
  "~/.local/share/nvim/lazy/telescope-file-browser.nvim",
  "~/.local/share/nvim/lazy/telescope-fzf-native.nvim",
  "~/.local/share/nvim/lazy/telescope-undo.nvim",
  "~/.local/share/nvim/lazy/telescope-zf-native.nvim",
  "~/.local/share/nvim/lazy/telescope.nvim",
  "~/.local/share/nvim/lazy/todo-comments.nvim",
  "~/.local/share/nvim/lazy/toggleterm.nvim",
  "~/.local/share/nvim/lazy/tokyonight.nvim",
  "~/.local/share/nvim/lazy/trouble.nvim",
  "~/.local/share/nvim/lazy/undotree",
  "~/.local/share/nvim/lazy/venv-selector.nvim",
  "~/.local/share/nvim/lazy/vim-fugitive",
  "~/.local/share/nvim/lazy/vim-illuminate",
  "~/.local/share/nvim/lazy/vim-sneak",
  "~/.local/share/nvim/lazy/vim-startuptime",
  "~/.local/share/nvim/lazy/vim-visual-multi",
  "~/.local/share/nvim/lazy/which-key.nvim",
  "~/.local/share/nvim/lazy/yanky.nvim",
}
local dirs = {
  "~/.local/share/nvim/lazy/oil.nvim",
  "~/.local/share/nvim/lazy/noice.nvim",
  "~/.local/share/nvim/lazy/neovim-session-manager",
  "~/Project/lua/fork/arrow.nvim",
  "~/.local/share/nvim/lazy/gitsigns.nvim",
  "~/.local/share/nvim/lazy/nvim-tree.lua",
  "~/Project/rust/neovide",
  "~/Project/rust/myneovide",
  "~/Project/rust/zed",
  "~/.local/share/nvim/lazy/nvim-treesitter",
  "~/Project/C/clox",
  "~/Project/C/neovim",
  "~/.local/share/nvim/lazy/LuaSnip",
  "~/.local/share/nvim/lazy/mini.completion",
  "~/Project/rust/bicask",
  "~/.local/share/nvim/lazy/cmp-nvim-lsp",
  "~/Project/lua/nvim-cmp",
  "~/Project/lua/origin/nvim-cmp",
  "~/Project/lua/color/nvim-cmp",
  "~/.local/share/nvim/lazy/incline.nvim",
  "~/.config/nvimlazy",
  "~/.local/share/nvim/lazy/lazy.nvim",
  "~/.local/share/nvim/lazy/LazyVim",
  "~/.local/share/nvim/lazy/mini.indentscope",
  "~/Project/lua/nvim-treesitter-context",
  "~/.local/share/nvim/lazy/nvim-cmp",
  "~/.local/share/nvim/lazy/telescope-zf-native.nvim",
  "~/.local/share/nvim/lazy/telescope-fzf-native.nvim",
  "~/.local/share/nvim/lazy/smart-open.nvim",
  "~/.local/share/nvim/lazy/hlchunk.nvim",
  "~/Project/lua/arrow.nvim",
  "~/.local/share/nvim/lazy/satellite.nvim",
  "~/.local/share/nvim/lazy/arrow.nvim",
  "~/Project/lua/glance.nvim",
  "~/Project/Go/leetcode",
  "~/.config/nvim_rust",
  "~/Project/rust/rust_leetcode",
  "~/.local/share/nvim/lazy/vim-illuminate",
  "~/.local/share/nvim/lazy/telescope.nvim",
  "~/.config/nvim",
  "~/.local/share/nvim/lazy/neovim-project",
  "~/.config/nvimlazy",
  "~/.local/share/nvim/lazy/lazy.nvim",
  "~/.local/share/nvim/lazy/LazyVim",
  "~/.local/share/nvim/lazy/mini.indentscope",
  "~/Project/lua/nvim-treesitter-context",
  "~/.local/share/nvim/lazy/nvim-cmp",
  "~/.local/share/nvim/lazy/telescope-zf-native.nvim",
  "~/.local/share/nvim/lazy/telescope-fzf-native.nvim",
  "~/.local/share/nvim/lazy/smart-open.nvim",
  "~/.local/share/nvim/lazy/hlchunk.nvim",
  "~/Project/lua/arrow.nvim",
  "~/.local/share/nvim/lazy/satellite.nvim",
  "~/.local/share/nvim/lazy/arrow.nvim",
  "~/Project/lua/glance.nvim",
  "~/Project/Go/leetcode",
  "~/.config/nvim_rust",
  "~/Project/rust/rust_leetcode",
  "~/.local/share/nvim/lazy/vim-illuminate",
  "~/.local/share/nvim/lazy/telescope.nvim",
  "~/.config/nvim",
  "~/.local/share/nvim/lazy/neovim-project",
}

return M
