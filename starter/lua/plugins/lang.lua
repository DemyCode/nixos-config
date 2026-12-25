local flake = '(builtins.getFlake "/home/nixos/nixos-config")'

local function ancestor(kind)
  local node = vim.treesitter.get_node()
  while node and node:type() ~= kind do
    node = node:parent()
  end
  return node
end

local function open_path()
  local node = ancestor("path_expression")
  if not node then
    return false
  end
  local text = vim.treesitter.get_node_text(node, 0)
  local path = vim.fs.normalize(vim.fs.joinpath(vim.fn.expand("%:p:h"), text))
  if vim.fn.isdirectory(path) == 1 then
    path = vim.fs.joinpath(path, "default.nix")
  end
  if not vim.uv.fs_stat(path) then
    return false
  end
  vim.cmd.edit(vim.fn.fnameescape(path))
  return true
end

local function open_input()
  local node = ancestor("select_expression")
  local name = node and vim.treesitter.get_node_text(node, 0):match("^inputs%.([%w_'-]+)")
  local root = name and vim.fs.root(0, "flake.nix")
  if not root then
    return false
  end
  local file = vim.fs.joinpath(root, "flake.nix")
  local pattern = "inputs%." .. vim.pesc(name) .. "[^%w_'-]"
  for i, line in ipairs(vim.fn.readfile(file)) do
    local col = (line .. " "):find(pattern)
    if col then
      vim.cmd.edit(vim.fn.fnameescape(file))
      vim.api.nvim_win_set_cursor(0, { i, col - 1 })
      return true
    end
  end
  return false
end

local function lsp_or_grep()
  local params = vim.lsp.util.make_position_params(0, "utf-16")
  local results = vim.lsp.buf_request_sync(0, "textDocument/definition", params, 3000) or {}
  for _, r in pairs(results) do
    if r.result and not vim.tbl_isempty(r.result) then
      Snacks.picker.lsp_definitions()
      return
    end
  end
  Snacks.picker.grep_word()
end

local function nix_goto()
  if open_path() or open_input() then
    return
  end
  lsp_or_grep()
end

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        nil_ls = { enabled = false },
        marksman = { mason = false },
        just = { mason = false },
        kotlin_language_server = { enabled = false },
        kotlin_lsp = { mason = false },
        nixd = {
          mason = false,
          keys = {
            { "gd", nix_goto, desc = "Goto Definition or Path" },
          },
          settings = {
            nixd = {
              nixpkgs = { expr = "import " .. flake .. ".inputs.nixpkgs { }" },
              formatting = { command = { "nixfmt" } },
              options = {
                nixos = { expr = flake .. ".nixosConfigurations.msi.options" },
                home_manager = {
                  expr = flake .. ".nixosConfigurations.msi.options.home-manager.users.type.getSubOptions [ ]",
                },
              },
            },
          },
        },
      },
    },
  },
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "kotlin-lsp" } },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      kind_filter = {
        nix = { "Field", "Function", "Variable", "Property", "Module", "Namespace" },
      },
    },
  },
  {
    "hedyhli/outline.nvim",
    opts = {
      symbol_folding = { autofold_depth = 2 },
    },
  },
  {
    "lervag/vimtex",
    init = function()
      vim.g.vimtex_compiler_method = "tectonic"
    end,
  },
}
