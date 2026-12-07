-- Headless first run for the nvim config in home/.config/nvim.
--
-- Installs everything LazyVim would otherwise fetch on first launch, and
-- waits for it, so nvim works offline (live image) and the first start isn't
-- a minute of downloads. Run it as the user who will use the config, with
-- --cmd (not -c), because part of it has to happen before init.lua:
--
--   nvim --headless --cmd 'luafile scripts/nvim-bootstrap.lua'
--
--   0. Before init.lua: clone lazy.nvim and LazyVim at their pinned commits.
--      Without this, a fresh install happens in rounds (LazyVim first, then
--      the plugins it imports) and lazy.nvim rewrites lazy-lock.json after the
--      first round with only what it has so far. The later rounds then come
--      down at upstream HEAD instead of the pinned commits, and with the
--      config symlinked that rewrite lands in the repo's lazy-lock.json.
--   1. Plugins: restore to lazy-lock.json, then check each one is installed
--      at its pinned commit and that lazy-lock.json is unchanged.
--   2. Treesitter parsers (LazyVim's ensure_installed, incl. extras), at the
--      revisions the pinned nvim-treesitter asks for.
--   3. Mason packages: LSP servers + tools, picked the same way LazyVim's
--      lsp/init.lua and mason.nvim spec pick them.
--   4. blink.cmp's prebuilt fuzzy matcher (fetched on first use otherwise).
--
-- If step 1 had to move plugins (a re-run after lazy-lock.json changed), the
-- old versions are already loaded, so steps 2-4 run in a fresh nvim.
--
-- Exits non-zero (and says what) if anything is missing at the end.
-- Re-running is cheap: everything already installed is skipped.

local TIMEOUT = 30 * 60 * 1000 -- per step; slow mirrors + old laptops

local script = assert(debug.getinfo(1, "S").source:match("^@(.+)$"), "run this with :luafile")
local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
local plugin_root = vim.fn.stdpath("data") .. "/lazy" -- lazy.nvim's default root

local function say(msg)
  -- leading newline: nvim's own progress messages don't end with one
  io.stdout:write("\n[nvim-bootstrap] " .. msg .. "\n")
  io.stdout:flush()
end

local function die(msg)
  io.stderr:write("[nvim-bootstrap] FAILED " .. msg .. "\n")
  vim.cmd("cquit 1")
end

local function readfile(path)
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local text = f:read("*a")
  f:close()
  return text
end

local function writefile(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

---@return string output, boolean ok
local function git(args)
  local out = vim.fn.system(vim.list_extend({ "git" }, args))
  return vim.trim(out), vim.v.shell_error == 0
end

local function shell_quote(s)
  return "'" .. s:gsub("'", [['\'']]) .. "'"
end

-- ------------------------------------------------------------ 0. before init.lua

if vim.g.lazy_did_setup then
  return die("too late: run this with --cmd, before init.lua:\n  nvim --headless --cmd 'luafile " .. script .. "'")
end

local pinned_text = readfile(lockfile)
if not pinned_text then
  return die("no " .. lockfile)
end
local pinned = vim.json.decode(pinned_text) ---@type table<string, {branch: string, commit: string}>

for name, url in pairs({
  ["lazy.nvim"] = "https://github.com/folke/lazy.nvim.git", -- init.lua would clone its stable branch
  LazyVim = "https://github.com/LazyVim/LazyVim.git",
}) do
  local dir = plugin_root .. "/" .. name
  if pinned[name] and not vim.uv.fs_stat(dir) then
    say("clone " .. name .. " at " .. pinned[name].commit)
    local out, ok = git({ "clone", "--quiet", "--filter=blob:none", url, dir })
    if ok then
      out, ok = git({ "-C", dir, "checkout", "--quiet", pinned[name].commit })
    end
    if not ok then
      vim.fn.delete(dir, "rf")
      return die("clone " .. name .. ": " .. out)
    end
  end
end

-- ------------------------------------------------------------ 1-4. after startup

local failed = {} ---@type string[]

local function step(name, fn)
  say(name)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    failed[#failed + 1] = name .. ": " .. tostring(err)
  end
end

local function finish()
  if #failed > 0 then
    for _, msg in ipairs(failed) do
      io.stderr:write("[nvim-bootstrap] FAILED " .. msg .. "\n")
    end
    vim.cmd("cquit 1")
  else
    say("done")
    vim.cmd("qall!")
  end
end

local function plugins()
  local moved = {} ---@type string[]
  step("plugins (lazy-lock.json)", function()
    local function head(dir)
      local out, ok = git({ "-C", dir, "rev-parse", "HEAD" })
      return ok and out or nil
    end

    local before = {}
    for name, plugin in pairs(require("lazy.core.config").plugins) do
      if plugin._.installed and not plugin._.is_local then
        before[name] = head(plugin.dir)
      end
    end

    require("lazy").restore({ wait = true, show = false })

    -- lazy rewrites lazy-lock.json after a restore. The same plugins at the
    -- same commits give the same file; keep the pinned one regardless, since
    -- with the config symlinked this is the repo's copy.
    if readfile(lockfile) ~= pinned_text then
      writefile(lockfile, pinned_text)
    end

    local missing, drifted = {}, {}
    for name, plugin in pairs(require("lazy.core.config").plugins) do
      if not plugin._.installed then
        missing[#missing + 1] = name
      elseif pinned[name] and not plugin._.is_local then
        local now = head(plugin.dir)
        if now ~= pinned[name].commit then
          drifted[#drifted + 1] = name .. " (" .. tostring(now) .. ")"
        end
        if before[name] and before[name] ~= now then
          moved[#moved + 1] = name
        end
      end
    end
    table.sort(missing)
    table.sort(drifted)
    if #missing > 0 then
      error("not installed: " .. table.concat(missing, ", "))
    end
    if #drifted > 0 then
      error("not at the lazy-lock.json commit: " .. table.concat(drifted, ", "))
    end
  end)
  return moved
end

local function parsers()
  step("treesitter parsers", function()
    local want = LazyVim.opts("nvim-treesitter").ensure_installed or {}
    require("lazy").load({ plugins = { "nvim-treesitter" } })
    local TS = require("nvim-treesitter")
    -- Safe to overlap with LazyVim's own async install: nvim-treesitter waits
    -- for a language that is already being installed instead of racing it.
    TS.install(want, { summary = true }):wait(TIMEOUT)
    -- parsers built earlier for another nvim-treesitter commit
    TS.update(want, { summary = true }):wait(TIMEOUT)

    local have = {}
    for _, lang in ipairs(TS.get_installed("parsers")) do
      have[lang] = true
    end
    local missing = vim.tbl_filter(function(lang)
      return not have[lang]
    end, want)
    if #missing > 0 then
      error("not installed: " .. table.concat(missing, ", "))
    end
  end)
end

local function mason()
  step("mason packages", function()
    require("lazy").load({ plugins = { "mason.nvim", "mason-lspconfig.nvim" } })
    local mr = require("mason-registry")

    local refreshed = false
    mr.refresh(function()
      refreshed = true
    end)
    if not vim.wait(5 * 60 * 1000, function()
      return refreshed
    end, 200) then
      error("mason registry refresh timed out")
    end

    -- Same selection as LazyVim: mason.nvim's ensure_installed (tools), plus
    -- every enabled lspconfig server that mason-lspconfig can map to a package
    -- unless the server sets `mason = false` (e.g. dartls, sourcekit).
    local want = {} ---@type table<string, true>
    for _, tool in ipairs(LazyVim.opts("mason.nvim").ensure_installed or {}) do
      want[tool] = true
    end
    local map = require("mason-lspconfig.mappings").get_mason_map().lspconfig_to_package
    for server, sopts in pairs(LazyVim.opts("nvim-lspconfig").servers or {}) do
      sopts = sopts == true and {} or (not sopts) and { enabled = false } or sopts
      if server ~= "*" and sopts.enabled ~= false and sopts.mason ~= false and map[server] then
        want[map[server]] = true
      end
    end
    for _, server in ipairs(LazyVim.opts("mason-lspconfig.nvim").ensure_installed or {}) do
      want[map[server] or server] = true
    end

    local names = vim.tbl_keys(want)
    table.sort(names)
    say("  " .. table.concat(names, " "))

    local pkgs = {}
    for _, name in ipairs(names) do
      local ok, pkg = pcall(mr.get_package, name)
      if not ok then
        failed[#failed + 1] = "mason: no such package " .. name
      else
        pkgs[#pkgs + 1] = pkg
        -- LazyVim's mason config may already have started this one.
        if not pkg:is_installed() and not pkg:is_installing() then
          pkg:install()
        end
      end
    end

    vim.wait(TIMEOUT, function()
      for _, pkg in ipairs(pkgs) do
        if pkg:is_installing() then
          return false
        end
      end
      return true
    end, 1000)

    local missing = {}
    for _, pkg in ipairs(pkgs) do
      if not pkg:is_installed() then
        missing[#missing + 1] = pkg.name
      end
    end
    if #missing > 0 then
      error("not installed: " .. table.concat(missing, ", "))
    end
  end)
end

local function blink()
  if not require("lazy.core.config").plugins["blink.cmp"] then
    return
  end
  step("blink.cmp fuzzy matcher", function()
    -- Loading it runs its setup, which starts the download and, once done,
    -- calls fuzzy.set_implementation("rust"), or "lua" if it gave up.
    require("lazy").load({ plugins = { "blink.cmp" } })
    local fuzzy = require("blink.cmp.fuzzy")
    if fuzzy.implementation_type == "rust" then
      return
    end
    local result
    local set = fuzzy.set_implementation
    fuzzy.set_implementation = function(impl)
      result = impl
      return set(impl)
    end
    vim.wait(TIMEOUT, function()
      return result ~= nil
    end, 200)
    if result ~= "rust" then
      error("no prebuilt binary (" .. (result or "timed out") .. "); completion would use the slower Lua matcher")
    end
  end)
end

local function main()
  local moved = plugins()
  if #moved > 0 and #failed == 0 and not vim.env.NVIM_BOOTSTRAP_FRESH then
    -- what's loaded is the code from before the move: hand over
    table.sort(moved)
    say("moved to the pinned commits: " .. table.concat(moved, ", ") .. "\n  continuing in a fresh nvim")
    vim.env.NVIM_BOOTSTRAP_FRESH = "1"
    local rc = os.execute(
      shell_quote(vim.v.progpath) .. " --headless --cmd " .. shell_quote("luafile " .. vim.fn.fnameescape(script))
    )
    vim.cmd((rc == 0 or rc == true) and "qall!" or "cquit 1")
    return
  end
  parsers()
  mason()
  blink()
  finish()
end

vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    vim.schedule(function()
      local ok, err = xpcall(main, debug.traceback)
      if not ok then
        die(tostring(err))
      end
    end)
  end,
})
