vim.g.base46_cache = vim.fn.stdpath "data" .. "/base46/"
vim.g.mapleader = ","

-- bootstrap lazy and all plugins
local lazypath = vim.fn.stdpath "data" .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(lazypath) then
  local repo = "https://github.com/folke/lazy.nvim.git"
  vim.fn.system { "git", "clone", "--filter=blob:none", repo, "--branch=stable", lazypath }
end

vim.opt.rtp:prepend(lazypath)

-- Regenerate the base46 cache if its build step never ran (e.g. the first
-- install was interrupted). Plugins read it during lazy.setup(), so this has
-- to happen first, with base46 and what it requires put on the rtp by hand
-- (lazy.setup() resets the rtp afterwards).
if not vim.uv.fs_stat(vim.g.base46_cache .. "defaults") then
  local deps = vim.tbl_map(function(name)
    return vim.fn.stdpath "data" .. "/lazy/" .. name
  end, { "base46", "ui", "plenary.nvim" })
  if vim.iter(deps):all(function(dir) return vim.uv.fs_stat(dir) ~= nil end) then
    vim.opt.rtp:prepend(deps)
    local ok, err = pcall(function()
      require("base46").load_all_highlights()
    end)
    if not ok then
      vim.notify("base46 cache rebuild failed: " .. err, vim.log.levels.WARN)
    end
  end
end

local lazy_config = require "configs.lazy"

-- load plugins
require("lazy").setup({
  {
    "NvChad/NvChad",
    lazy = false,
    branch = "v2.5",
    import = "nvchad.plugins",
  },

  { import = "plugins" },
}, lazy_config)

-- load theme
for _, name in ipairs { "defaults", "statusline" } do
  local path = vim.g.base46_cache .. name
  if vim.uv.fs_stat(path) then
    dofile(path)
  else
    vim.notify("base46 cache missing: " .. path .. " (run :Lazy build base46)", vim.log.levels.WARN)
  end
end

require "options"
require "autocmds"

vim.schedule(function()
  require "mappings"
end)
