-- nvim-treesitter's main branch no longer auto-starts parsers, so something
-- must call vim.treesitter.start(). quarto-nvim registers `quarto` as an
-- alias for the markdown parser in its own ftplugin, but LazyVim's treesitter
-- autocmd gates on language.get_lang('quarto') and may run before that alias
-- exists -- in which case no parser ever starts and otter reports
-- "No treesitter parser found". after/ftplugin runs once the alias is
-- registered, and this is idempotent if LazyVim already started it.
pcall(vim.treesitter.start, 0, "markdown")

-- Same cell settings as python, so <leader>r keymaps behave consistently.
vim.b.slime_bracketed_paste = 1
