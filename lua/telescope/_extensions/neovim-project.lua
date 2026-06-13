local has_telescope, telescope = pcall(require, "telescope")

if not has_telescope then
  return
end

local finders = require("telescope.finders")
local pickers = require("telescope.pickers")
local telescope_config = require("telescope.config").values
local actions = require("telescope.actions")
local state = require("telescope.actions.state")
local entry_display = require("telescope.pickers.entry_display")

local path = require("neovim-project.utils.path")
local history = require("neovim-project.utils.history")
local project = require("neovim-project.project")

local function is_open_in_neovide(cwd)
  if type(_G.neovide) ~= "table" or type(_G.neovide.is_window_cwd_open) ~= "function" then
    return false
  end

  local ok, is_open = pcall(_G.neovide.is_window_cwd_open, cwd)
  return ok and is_open or false
end

----------
-- Actions
----------
local function create_finder(discover)
  local results
  if discover then
    results = path.get_all_projects()
  else
    results = history.get_recent_projects()
    -- results = path.fix_symlinks_for_history(results)
    -- Reverse results
    for i = 1, math.floor(#results / 2) do
      results[i], results[#results - i + 1] = results[#results - i + 1], results[i]
    end
  end

  local entries = {}
  for index, entry in ipairs(results) do
    entries[#entries + 1] = {
      value = entry,
      open = is_open_in_neovide(entry),
      original_index = index,
    }
  end

  table.sort(entries, function(a, b)
    if a.open ~= b.open then
      return a.open
    end
    return a.original_index < b.original_index
  end)

  local displayer = entry_display.create({
    separator = " ",
    items = {
      {
        width = 30,
      },
      {
        width = 3,
      },
      {
        remaining = true,
      },
    },
  })

  local function make_display(entry)
    local indicator = entry.open and "[+]" or ""
    return displayer({ entry.name, { indicator, "Comment" }, { entry.value, "Comment" } })
  end

  return finders.new_table({
    results = entries,
    entry_maker = function(entry)
      local name = vim.fn.fnamemodify(entry.value, ":t")
      return {
        display = make_display,
        name = name,
        value = entry.value,
        open = entry.open,
        ordinal = (entry.open and "0 " or "1 ") .. name .. " " .. entry.value,
      }
    end,
  })
end

local function change_working_directory(prompt_bufnr)
  local selected_entry = state.get_selected_entry()
  if selected_entry == nil then
    actions.close(prompt_bufnr)
    return
  end
  local dir = selected_entry.value
  actions.close(prompt_bufnr)
  -- session_manager will change session
  project.switch_project(dir)
end

local function delete_project(prompt_bufnr)
  local selectedEntry = state.get_selected_entry()
  if selectedEntry == nil then
    actions.close(prompt_bufnr)
    return
  end
  local dir = selectedEntry.value
  local choice = vim.fn.confirm("Delete '" .. dir .. "' from project list?", "&Yes\n&No", 2)

  if choice == 1 then
    history.delete_project(dir)
    project.delete_session(dir)

    local finder = create_finder(false)
    state.get_current_picker(prompt_bufnr):refresh(finder, {
      reset_prompt = true,
    })
  end
end

local function close_project_instance(prompt_bufnr)
  local selected_entry = state.get_selected_entry()
  if selected_entry == nil or not selected_entry.open then
    return
  end

  if not project.close_project_instance(selected_entry.value) then
    return
  end

  vim.defer_fn(function()
    local picker = state.get_current_picker(prompt_bufnr)
    if picker == nil then
      return
    end

    picker:refresh(create_finder(false), {
      reset_prompt = true,
    })
  end, 150)
end

---Main entrypoint for Telescope.
---@param opts table
local function project_history(opts)
  opts = opts or {}

  pickers
    .new(opts, {
      prompt_title = "Recent Projects",
      finder = create_finder(false),
      previewer = false,
      sorter = telescope_config.generic_sorter(opts),
      attach_mappings = function(prompt_bufnr, map)
        map("n", "d", delete_project, { nowait = true })
        map("n", "x", close_project_instance, { nowait = true })
        -- map("i", "<c-d>", delete_project)

        local on_project_selected = function()
          change_working_directory(prompt_bufnr)
        end
        actions.select_default:replace(on_project_selected)
        return true
      end,
    })
    :find()
end

---@param opts table
local function project_discover(opts)
  opts = opts or {}

  pickers
    .new(opts, {
      prompt_title = "Discover Projects",
      finder = create_finder(true),
      previewer = false,
      sorter = telescope_config.generic_sorter(opts),
      attach_mappings = function(prompt_bufnr)
        local on_project_selected = function()
          change_working_directory(prompt_bufnr)
        end
        actions.select_default:replace(on_project_selected)
        return true
      end,
    })
    :find()
end
return telescope.register_extension({
  exports = {
    ["neovim-project"] = project_history,
    history = project_history,
    discover = project_discover,
  },
})
