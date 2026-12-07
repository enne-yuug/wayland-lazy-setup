-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
vim.api.nvim_set_keymap("i", "jk", "<Esc>", { noremap = false })

-- Inlay hints are disabled by default (see lua/plugins/lsp.lua) and toggled
-- with <leader>uh, which LazyVim maps to Snacks.toggle.inlay_hints().
