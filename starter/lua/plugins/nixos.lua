return {
  {
    "mason-org/mason.nvim",
    opts = { PATH = "append" },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "just" } },
  },
}
