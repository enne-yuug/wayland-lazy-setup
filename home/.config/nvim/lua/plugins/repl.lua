-- REPL-driven Python: send `# %%` cells to a live IPython session.
-- Transport is vim-slime with the "neovim" target (no tmux required).
local function repl()
  return require("util.repl")
end

return {
  {
    "jpalardy/vim-slime",
    ft = { "python", "quarto", "markdown" },
    init = function()
      vim.g.slime_target = "neovim"
      vim.g.slime_no_mappings = 1

      -- Resolve the REPL channel automatically instead of prompting. slime
      -- re-validates b:slime_config before every send and re-runs config when
      -- the job id is stale, so a dead REPL self-heals through this hook.
      vim.g.slime_get_jobid = function()
        return require("util.repl").jobid()
      end

      -- NOTE: do NOT set slime_dont_ask_default or slime_default_config.
      -- Both make s:SlimeGetConfig() return before it dispatches to the
      -- target's config step -- which is where slime_get_jobid is called.
      -- Setting them to "skip the prompt" disables the very mechanism that
      -- makes the prompt unnecessary, and every send fails with
      -- "Config is empty".
    end,
    keys = {
      -- stylua: ignore start
      { "<leader>rr", function() repl().send_cell_and_advance() end, ft = { "python", "quarto", "markdown" }, desc = "Send cell + advance" },
      { "<leader>rr", function() repl().send_visual() end, mode = "x", ft = { "python", "quarto", "markdown" }, desc = "Send selection" },
      { "<leader>rR", function() repl().send_cell() end, ft = { "python", "quarto", "markdown" }, desc = "Send cell (stay)" },
      { "<leader>rl", function() repl().send_line() end, ft = { "python", "quarto", "markdown" }, desc = "Send line" },
      { "<leader>ra", function() repl().send_file() end, ft = { "python", "quarto", "markdown" }, desc = "Send whole file" },
      { "<leader>rj", function() repl().next_cell() end, ft = { "python", "quarto", "markdown" }, desc = "Next cell" },
      { "<leader>rk", function() repl().prev_cell() end, ft = { "python", "quarto", "markdown" }, desc = "Previous cell" },
      { "<leader>rs", function() repl().focus() end, ft = { "python", "quarto", "markdown" }, desc = "Start / focus REPL" },
      { "<leader>rt", function() repl().toggle() end, ft = { "python", "quarto", "markdown" }, desc = "Toggle REPL window" },
      { "<leader>rx", function() repl().kill() end, ft = { "python", "quarto", "markdown" }, desc = "Kill REPL" },
      { "<leader>ri", function() repl().interrupt() end, ft = { "python", "quarto", "markdown" }, desc = "Interrupt REPL" },
      { "<leader>rd", function() repl().open_in_visidata() end, ft = { "python", "quarto", "markdown" }, desc = "DataFrame -> VisiData" },
      { "<leader>rC", "<cmd>SlimeConfig<cr>", ft = { "python", "quarto", "markdown" }, desc = "Slime config (manual)" },
      -- stylua: ignore end
    },
  },
  {
    "folke/which-key.nvim",
    opts = {
      spec = {
        { "<leader>r", group = "run/repl", mode = { "n", "x" } },
      },
    },
  },
}
