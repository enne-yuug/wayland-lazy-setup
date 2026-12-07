-- Quarto: prose documents with embedded, runnable code chunks.
-- otter.nvim is the interesting half -- it gives real LSP completion and
-- diagnostics *inside* the code chunks, which markdown-ish formats normally
-- break.
return {
  {
    "quarto-dev/quarto-nvim",
    ft = { "quarto" },
    dependencies = {
      "jmbuhr/otter.nvim",
      "nvim-treesitter/nvim-treesitter",
    },
    opts = {
      lspFeatures = {
        enabled = true,
        languages = { "python", "bash", "lua" },
      },
      -- codeRunner already defaults to enabled with default_method="slime",
      -- and quarto's slime runner is a thin wrapper over slime#send(), so the
      -- g:slime_get_jobid wiring in lua/plugins/repl.lua covers .qmd too.
      codeRunner = {
        enabled = true,
        default_method = "slime",
      },
    },
  },
}
