-- Render Markdown in the buffer: headings, tables, code blocks, links.
-- Only the plugin, not LazyVim's lang.markdown extra: that one also adds a
-- linter that shows warnings and can change files on save.
return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.icons" },
    opts = {},
    keys = {
      { "<leader>um", "<cmd>RenderMarkdown toggle<cr>", ft = "markdown", desc = "Toggle Markdown rendering" },
    },
  },
}
