local options = {
  formatters = {
    ruff_format = {
      command = function(_, ctx)
        return require("util.ruff").find(ctx.dirname)
      end,
    },
    ruff_organize_imports = {
      command = function(_, ctx)
        return require("util.ruff").find(ctx.dirname)
      end,
    },
    -- yamlfmt can only always add or always strip the leading "---", so keep
    -- whatever the file already has
    yamlfmt = {
      prepend_args = function(_, ctx)
        for _, line in ipairs(vim.api.nvim_buf_get_lines(ctx.buf, 0, -1, false)) do
          if not line:match "^%s*$" and not line:match "^%s*#" then
            local present = line:match "^%-%-%-" ~= nil
            return { "-formatter", "include_document_start=" .. tostring(present) }
          end
        end
        return {}
      end,
    },
  },

  formatters_by_ft = {
    lua = { "stylua" },
    python = { "ruff_organize_imports", "ruff_format" },
    yaml = { "yamlfmt" },
    helm = {},
    json = { "prettier" },
    jsonc = { "prettier" },
    markdown = { "prettier" },
    sh = { "shfmt" },
    bash = { "shfmt" },
    terraform = { "terraform_fmt" },
    ["terraform-vars"] = { "terraform_fmt" },
    hcl = { "terraform_fmt" },
  },

  format_on_save = function(bufnr)
    -- keep Tailscale policy files as they are; prettier would reformat them
    if vim.api.nvim_buf_get_name(bufnr):match "%.hujson$" then return end
    local ft = vim.bo[bufnr].filetype
    -- terraform_fmt can be slow when initialising providers
    local timeout = vim.list_contains({ "terraform", "terraform-vars", "hcl" }, ft) and 5000
      or vim.list_contains({ "yaml", "json", "jsonc", "markdown", "helm" }, ft) and 2000
      or 500
    return { timeout_ms = timeout, lsp_fallback = true }
  end,
}

return options
