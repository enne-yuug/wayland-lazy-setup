return {
  "neovim/nvim-lspconfig",
  opts = {
    -- Disable LSP inlay hints by default.
    -- Toggle them at runtime with <leader>uh (LazyVim's Snacks toggle).
    inlay_hints = { enabled = false },
  },
}
