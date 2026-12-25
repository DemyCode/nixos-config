return {
  {
    "benlubas/molten-nvim",
    version = "^1.0.0",
    dependencies = { "3rd/image.nvim" },
    build = ":UpdateRemotePlugins",
    ft = { "python", "markdown", "quarto" },
    cmd = { "MoltenInit" },
    init = function()
      vim.g.molten_image_provider = "image.nvim"
      vim.g.molten_output_win_max_height = 20
      vim.g.molten_auto_open_output = false
      vim.g.molten_virt_text_output = true
      vim.g.molten_wrap_output = true
    end,
    keys = {
      { "<leader>ji", "<cmd>MoltenInit<cr>", desc = "Init Kernel" },
      { "<leader>jl", "<cmd>MoltenEvaluateLine<cr>", desc = "Run Line" },
      { "<leader>jr", "<cmd>MoltenReevaluateCell<cr>", desc = "Re-run Cell" },
      { "<leader>jr", ":<C-u>MoltenEvaluateVisual<cr>gv", mode = "v", desc = "Run Selection" },
      { "<leader>je", "<cmd>MoltenEvaluateOperator<cr>", desc = "Run Operator" },
      { "<leader>jo", "<cmd>noautocmd MoltenEnterOutput<cr>", desc = "Enter Output" },
      { "<leader>jh", "<cmd>MoltenHideOutput<cr>", desc = "Hide Output" },
      { "<leader>jd", "<cmd>MoltenDelete<cr>", desc = "Delete Cell" },
      { "<leader>jx", "<cmd>MoltenInterrupt<cr>", desc = "Interrupt" },
      { "<leader>jR", "<cmd>MoltenRestart!<cr>", desc = "Restart Kernel" },
    },
  },
  {
    "3rd/image.nvim",
    opts = {
      backend = "kitty",
      processor = "magick_cli",
      max_width = 100,
      max_height = 12,
      max_height_window_percentage = math.huge,
      max_width_window_percentage = math.huge,
      window_overlap_clear_enabled = true,
      window_overlap_clear_ft_ignore = { "cmp_menu", "cmp_docs", "snacks_notif", "" },
    },
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>j", group = "jupyter" } } },
  },
}
