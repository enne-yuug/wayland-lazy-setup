-- vim-slime settings for Python buffers.
-- Both of these are buffer-local on purpose.

-- Let IPython handle indentation via bracketed paste rather than slime's
-- regex dedenting. Deliberately NOT global: the maintainer reproduced
-- corruption with R and irb on Ghostty, and the neovim target sends the
-- paste escapes unconditionally with no capability detection. Python is the
-- one REPL confirmed unaffected.
vim.b.slime_bracketed_paste = 1

-- Anchored: slime does a bare search() for this, so an unanchored "# %%"
-- would also match the substring inside a docstring or a comment about cells.
vim.b.slime_cell_delimiter = "^\\s*# %%"
