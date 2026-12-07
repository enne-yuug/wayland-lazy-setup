return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "swift" } },
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        sourcekit = {
          -- xcrun only exists on macOS; on Linux sourcekit-lsp ships with the Swift toolchain
          cmd = vim.fn.has("mac") == 1 and { "xcrun", "sourcekit-lsp" } or { "sourcekit-lsp" },
          capabilities = {
            workspace = {
              didChangeWatchedFiles = { dynamicRegistration = true },
            },
          },
        },
      },
    },
  },
}
