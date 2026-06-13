local M = {}

local history = require("neovim-project.utils.history")
local manager = require("session_manager")
local path = require("neovim-project.utils.path")
local payload = require("neovim-project.payload")
local utils = require("session_manager.utils")
local config = require("neovim-project.config")

M.save_project_waiting = false
M.pending_restore_cwd = nil

local function has_neovide_cwd_api()
  return type(_G.neovide) == "table"
    and type(_G.neovide.is_window_cwd_open) == "function"
    and type(_G.neovide.focus_window_for_cwd) == "function"
    and type(_G.neovide.open_window_for_cwd) == "function"
end

local function has_neovide_close_cwd_api()
  return type(_G.neovide) == "table"
    and type(_G.neovide.is_window_cwd_open) == "function"
    and type(_G.neovide.close_window_for_cwd) == "function"
end

local function sync_neovide_window_cwd(dir)
  if type(_G.neovide) == "table" and type(_G.neovide.set_window_cwd) == "function" then
    _G.neovide.set_window_cwd(dir)
  end
end

M.capture_pending_restore_cwd = function()
  if type(_G.neovide) ~= "table" or type(_G.neovide.consume_pending_restore_cwd) ~= "function" then
    M.pending_restore_cwd = nil
    return nil
  end

  local ok, requested_cwd = pcall(_G.neovide.consume_pending_restore_cwd)
  if not ok or requested_cwd == nil or requested_cwd == vim.NIL then
    M.pending_restore_cwd = nil
    return nil
  end

  M.pending_restore_cwd = requested_cwd
  return requested_cwd
end

M.setup_autocmds = function()
  local augroup = vim.api.nvim_create_augroup("neovim-project", { clear = true })

  -- setup events for neo-tree when it's loaded
  vim.api.nvim_create_autocmd({ "FileType" }, {
    pattern = "neo-tree",
    group = augroup,
    once = true,
    callback = require("neovim-project.utils.neo-tree").setup_events_for_neotree,
  })
  -- save history to file when exit nvim
  vim.api.nvim_create_autocmd({ "VimLeavePre" }, {
    pattern = "*",
    group = augroup,
    callback = function()
      history.write_projects_to_history()
    end,
  })
  -- add project to history when open nvim in project's directory
  vim.api.nvim_create_autocmd({ "User" }, {
    pattern = "SessionLoadPost",
    group = augroup,
    once = true,
    callback = function()
      if path.dir_pretty ~= nil then
        history.add_session_project(path.dir_pretty)
      end
    end,
  })
  -- switch project after save previous session
  vim.api.nvim_create_autocmd({ "User" }, {
    pattern = "SessionSavePost",
    group = augroup,
    callback = function()
      M.save_project_waiting = true
    end,
  })
  -- add more state data to the session file via global variable
  vim.api.nvim_create_autocmd({ "User" }, {
    pattern = "SessionSavePre",
    group = augroup,
    callback = function()
      payload.pre_save()
    end,
  })
  -- 1. Trigger FileType autocmd to attach lsp server to the active buffer
  -- 2. Restore saved state data from the global var in the session file
  vim.api.nvim_create_autocmd({ "User" }, {
    pattern = "SessionLoadPost",
    group = augroup,
    callback = function()
      if config.options.filetype_autocmd_timeout > 0 then
        vim.defer_fn(function()
          vim.api.nvim_command("silent! doautocmd FileType")
        end, config.options.filetype_autocmd_timeout)
      end
      payload.load_post()
      if path.dir_pretty == nil then
        path.dir_pretty = path.cwd()
      end
      sync_neovide_window_cwd(vim.loop.cwd())
    end,
  })
  vim.api.nvim_create_autocmd({ "VimEnter" }, {
    group = augroup,
    once = true,
    callback = function()
      vim.schedule(function()
        if M.pending_restore_cwd == nil then
          return
        end

        local requested_cwd = M.pending_restore_cwd
        M.pending_restore_cwd = nil
        path.dir_pretty = path.short_path(requested_cwd)
        M.load_session(requested_cwd)
      end)
    end,
  })
  -- Exit from session when directory changed from outside
  vim.api.nvim_create_autocmd({ "DirChangedPre" }, {
    pattern = "global",
    group = augroup,
    callback = function(event)
      if path.dir_pretty == nil then
        return
      end
      if path.dir_pretty ~= path.short_path(event.file) then
        -- directory changed from outside
        history.write_projects_to_history()
        local dir = path.dir_pretty
        -- vim.notify("CWD Changed! Exit from session " .. dir, vim.log.levels.INFO, { title = "Neovim Project" })
        path.dir_pretty = nil
        utils.is_session = false
        -- touch session file to update mtime and auto load it on next start
        local sessions = utils.get_sessions()
        for idx, session in ipairs(sessions) do
          if path.short_path(session.dir.filename) == dir then
            local Path = require("plenary.path")
            return Path:new(sessions[idx].filename):touch()
          end
        end
      end
    end,
  })
end

M.delete_session = function(dir)
  if utils.is_session and dir == path.cwd() then
    utils.is_session = false
  end
  local sessions = utils.get_sessions()
  for idx, session in ipairs(sessions) do
    if path.short_path(session.dir.filename) == dir then
      local Path = require("plenary.path")
      return Path:new(sessions[idx].filename):rm()
    end
  end
end

M.in_session = function()
  return utils.is_exist_in_session()
end

M.switch_after_save_session = function(dir)
  -- Switch project after saving current session
  --
  -- save current session
  -- before switch project
  M.save_project_waiting = true
  -- vim.api.nvim_exec_autocmds("User", {
  --   pattern = "SessionLoadPre",
  -- })
  manager.save_current_session()
  -- wait for SessionSavePost autocmd or timeout 2 sec
  vim.wait(2000, function()
    return not M.switing_project
  end, 1)
  M.load_session(dir)
end

M.load_session = function(dir)
  if not dir then
    return
  end
  vim.api.nvim_exec_autocmds("User", {
    pattern = "LoadSessionPre",
  })
  if path.cwd() ~= dir then
    path.dir_pretty = path.short_path(dir)
    vim.g.begin_change_dir = true
    vim.api.nvim_set_current_dir(dir)
  end

  M.start_session_here()
end

M.start_session_here = function()
  -- load session or create new one if not exists
  local cwd = path.cwd()
  if not cwd then
    return
  end
  local fullpath = vim.fn.expand(cwd)
  local session = require("session_manager.config").dir_to_session_filename(fullpath)
  if session:exists() then
    manager.load_current_dir_session(false)
  else
    vim.cmd("silent! %bd") -- close all buffers from previous session
    -- create empty session
    manager.save_current_session()
  end
  -- add to history
  if path.dir_pretty ~= nil then
    history.add_session_project(path.dir_pretty)
  else
    history.add_session_project(cwd)
  end
  sync_neovide_window_cwd(fullpath)
end

M.create_commands = function()
  -- Create user commands

  -- Open the previous session
  vim.api.nvim_create_user_command("NeovimProjectLoadRecent", function(args)
    local cnt = args.count
    if cnt < 1 then
      -- cnt is an offset from the last session in history
      if M.in_session() then
        cnt = 1 -- skip current session
      else
        cnt = 0
      end
    end
    local recent = history.get_recent_projects()
    local index = #recent - cnt
    if index < 1 then
      index = 1
    end
    if #recent > 0 then
      M.switch_project(recent[index])
    else
      vim.notify("No recent projects")
    end
  end, { nargs = 0, count = true })

  -- Open the project from the history by name
  vim.api.nvim_create_user_command("NeovimProjectLoadHist", function(args)
    local arg = args.args
    local recentprojects = history.get_recent_projects()
    local recent = {}
    for _, v in ipairs(recentprojects) do
      local val = string.gsub(v, "\\", "/")
      table.insert(recent, val)
    end

    if vim.tbl_contains(recent, arg) then
      M.switch_project(arg)
    else
      vim.notify("Project not found")
    end
  end, {
    nargs = 1,
    complete = function()
      local recentprojects = history.get_recent_projects()
      local recent = {}
      for _, v in ipairs(recentprojects) do
        local val = string.gsub(v, "\\", "/")
        table.insert(recent, val)
      end
      return recent
    end,
  })

  -- Open the project from all projects by name
  vim.api.nvim_create_user_command("NeovimProjectLoad", function(args)
    local arg = args.args
    local allprojects = path.get_all_projects()
    local projects = {}
    for _, v in ipairs(allprojects) do
      local val = string.gsub(v, "\\", "/")
      table.insert(projects, val)
    end

    if vim.tbl_contains(projects, arg) then
      M.switch_project(arg)
    else
      vim.notify("Project not found")
    end
  end, {
    nargs = 1,
    complete = function()
      local projects = {}
      local allprojects = path.get_all_projects()
      for _, v in ipairs(allprojects) do
        local val = string.gsub(v, "\\", "/")
        table.insert(projects, val)
      end
      return projects
    end,
  })
end

M.switch_project = function(dir)
  if has_neovide_cwd_api() then
    local ok, is_open = pcall(_G.neovide.is_window_cwd_open, dir)
    if ok and is_open then
      pcall(_G.neovide.focus_window_for_cwd, dir)
      return
    end

    pcall(_G.neovide.open_window_for_cwd, dir)
    return
  end

  if M.in_session() then
    M.switch_after_save_session(dir)
  else
    M.load_session(dir)
  end
end

M.close_project_instance = function(dir)
  if not has_neovide_close_cwd_api() then
    return false
  end

  local ok, is_open = pcall(_G.neovide.is_window_cwd_open, dir)
  if not ok or not is_open then
    return false
  end

  local close_ok, did_close = pcall(_G.neovide.close_window_for_cwd, dir)
  return close_ok and did_close or false
end

M.init = function()
  M.setup_autocmds()
  M.create_commands()
end

return M
