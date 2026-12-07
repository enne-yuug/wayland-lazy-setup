-- IPython REPL management + cell motions for vim-slime.
--
-- Two jobs:
--   1. Launch IPython in the project's venv and tell vim-slime where it is,
--      so you never see the :SlimeConfig job-id prompt.
--   2. Provide `# %%` cell motions, so we don't need vim-slime-cells (which
--      rebinds ic/ac globally and would shadow mini.ai's class textobjects).

local M = {}

-- Snacks keeps its terminal registry in a weak-valued table, so hold our own
-- reference or a live REPL can be garbage collected out from under us.
---@type table<string, snacks.win>
M.terms = {}

local DEFAULT_DELIM = "^\\s*# %%"

function M.root()
  return vim.fs.root(0, { "pyproject.toml", "uv.lock", ".venv", ".git" }) or vim.uv.cwd()
end

-- Prefer the project's own interpreter so the REPL sees the same packages the
-- LSP does. `uv run --with` is the fallback for a directory with no venv yet.
function M.cmd(root)
  local candidates = { root .. "/.venv/bin/ipython" }
  if vim.env.VIRTUAL_ENV then
    table.insert(candidates, vim.env.VIRTUAL_ENV .. "/bin/ipython")
  end
  for _, path in ipairs(candidates) do
    if vim.uv.fs_stat(path) then
      return { path }
    end
  end
  if vim.fn.executable("uv") == 1 then
    return { "uv", "run", "--with", "ipython", "ipython" }
  end
  return { "ipython" }
end

-- count=1 is deliberate: Snacks hashes v:count1 into the terminal identity,
-- so without it `3<leader>rr` would silently open a second REPL.
local function term_opts(root)
  return {
    cwd = root,
    count = 1,
    interactive = false, -- keep focus in the code buffer; survive a crash
    start_insert = false,
    auto_insert = false,
    auto_close = false,
    win = { position = "right", width = 0.42 },
  }
end

---Ensure a REPL exists for this project. Returns its channel id.
---@param focus boolean|nil leave the cursor in the REPL window
---@return integer|nil
function M.ensure(focus)
  local root = M.root()
  local prev_win = vim.api.nvim_get_current_win()

  local term, created = Snacks.terminal.get(M.cmd(root), term_opts(root))
  if not term then
    return nil
  end
  M.terms[root] = term

  -- A freshly spawned IPython isn't ready for input yet. Block briefly so the
  -- first send doesn't race the interpreter's startup.
  if created then
    vim.wait(20000, function()
      if not (term.buf and vim.api.nvim_buf_is_valid(term.buf)) then
        return false
      end
      local lines = vim.api.nvim_buf_get_lines(term.buf, 0, -1, false)
      return table.concat(lines, "\n"):match("In %[%d+%]") ~= nil
    end, 100)
  end

  if not focus and vim.api.nvim_win_is_valid(prev_win) then
    vim.api.nvim_set_current_win(prev_win)
  end

  if term.buf and vim.api.nvim_buf_is_valid(term.buf) then
    return vim.bo[term.buf].channel
  end
end

---Hook for vim.g.slime_get_jobid. Called by slime whenever it needs to
---resolve a target -- including after a REPL dies, which makes restarts
---self-healing.
function M.jobid()
  return M.ensure(false)
end

function M.toggle()
  local root = M.root()
  Snacks.terminal.toggle(M.cmd(root), term_opts(root))
end

function M.focus()
  M.ensure(true)
end

function M.kill()
  local root = M.root()
  local term = M.terms[root] or Snacks.terminal.get(M.cmd(root), { create = false, cwd = root, count = 1 })
  if term and term.buf and vim.api.nvim_buf_is_valid(term.buf) then
    local chan = vim.bo[term.buf].channel
    if chan and chan > 0 then
      pcall(vim.fn.jobstop, chan)
    end
    pcall(function()
      term:close()
    end)
  end
  M.terms[root] = nil
end

function M.interrupt()
  local root = M.root()
  local term = M.terms[root]
  if term and term.buf and vim.api.nvim_buf_is_valid(term.buf) then
    vim.fn.chansend(vim.bo[term.buf].channel, "\003")
  end
end

---------------------------------------------------------------------------
-- Cell motions
---------------------------------------------------------------------------

local function delim()
  return vim.b.slime_cell_delimiter or DEFAULT_DELIM
end

function M.next_cell()
  if vim.fn.search(delim(), "W") == 0 then
    vim.cmd("normal! G")
  end
end

function M.prev_cell()
  vim.fn.search(delim(), "bW")
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------

-- slime#send() checks ValidEnv *before* resolving config, and ValidEnv fails
-- when no terminal exists anywhere -- so the jobid hook never gets a chance on
-- a cold start. Always create the REPL first; the hook is the recovery path
-- for a restarted REPL, not the creation path.
local function with_repl(fn)
  return function()
    if not M.ensure(false) then
      vim.notify("Could not start an IPython REPL", vim.log.levels.ERROR)
      return
    end
    fn()
  end
end

M.send_cell = with_repl(function()
  if vim.bo.filetype == "quarto" then
    require("quarto.runner").run_cell()
  else
    vim.fn["slime#send_cell"]()
  end
end)

M.send_cell_and_advance = with_repl(function()
  if vim.bo.filetype == "quarto" then
    require("quarto.runner").run_cell()
  else
    vim.fn["slime#send_cell"]()
  end
  M.next_cell()
end)

M.send_line = with_repl(function()
  vim.fn["slime#send_lines"](vim.v.count1)
end)

M.send_file = with_repl(function()
  vim.fn["slime#send_range"](1, vim.api.nvim_buf_line_count(0))
end)

M.send_visual = with_repl(function()
  -- leave visual mode first so '< and '> are set
  vim.cmd('execute "normal! \\<esc>"')
  vim.fn["slime#send_range"](vim.fn.line("'<"), vim.fn.line("'>"))
end)

---------------------------------------------------------------------------
-- DataFrame -> VisiData
---------------------------------------------------------------------------

-- csvview and visidata only see files; neither can see `df` in memory.
-- Dump the object under the cursor to CSV in the live session, then open it.
M.open_in_visidata = with_repl(function()
  local ident = vim.fn.expand("<cword>")
  if ident == "" then
    return
  end
  local path = vim.fn.tempname() .. ".csv"
  vim.fn["slime#send"](
    string.format("%s.to_csv(%q, index=False)\r", ident, path)
  )
  vim.defer_fn(function()
    if vim.uv.fs_stat(path) then
      Snacks.terminal.open({ "vd", path }, { count = 2, interactive = true })
    else
      vim.notify(("`%s` did not produce a CSV (not a DataFrame?)"):format(ident), vim.log.levels.WARN)
    end
  end, 1500)
end)

return M
