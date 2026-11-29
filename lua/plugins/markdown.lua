return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-mini/mini.icons",
    },
    ft = { "markdown", "norg", "rmd", "org", "codecompanion" },
    opts = {
      file_types = { "markdown", "norg", "rmd", "org", "codecompanion" },
    },
    keys = {
      {
        "<leader>Mr",
        "<cmd>RenderMarkdown toggle<cr>",
        desc = "Render Markdown en buffer (Activar/Desactivar)",
      },
    },
  },
}
