-- Read and run other people's .ipynb files as plain `# %%` text.
return {
  {
    -- goerz rather than the more-starred GCBallesteros fork: the latter's
    -- health.lua calls vim.health.report_start, which was removed in nvim
    -- 0.12, and it shells out via a sibling temp file next to the notebook.
    -- This one pipes through jupytext on stdin/stdout.
    "goerz/jupytext.nvim",
    version = "0.2.0",
    lazy = false, -- its BufReadCmd must exist before any .ipynb is opened
    opts = {
      -- py:percent, not py:hydrogen. Both emit `# %%` cell markers, but
      -- hydrogen leaves magics as bare lines (`%matplotlib inline`), which
      -- pyright and ruff flag as syntax errors on every notebook you open.
      -- percent comments them out; the IPython profile sets %matplotlib
      -- globally anyway.
      format = "py:percent",
      -- Pass --update, so saving preserves the notebook's existing cell
      -- outputs instead of blanking them.
      update = true,
    },
  },
  {
    -- gitsigns diffs the .ipynb JSON on disk against the .py view in the
    -- buffer, which produces nonsense signs and blame.
    "lewis6991/gitsigns.nvim",
    optional = true,
    opts = {
      on_attach = function(bufnr)
        if vim.api.nvim_buf_get_name(bufnr):match("%.ipynb$") then
          return false
        end
      end,
    },
  },
}
