return {
  "nvim-flutter/flutter-tools.nvim",
  lazy = false,
  dependencies = {
    "nvim-lua/plenary.nvim",
    "stevearc/dressing.nvim",
  },
  config = function()
    require("flutter-tools").setup({
      decorations = {
        statusline = {
          device = true,
        },
      },
      dev_log = {
        enabled = false,
      },
    })

    vim.api.nvim_create_autocmd("BufEnter", {
      pattern = "*flutter*",
      callback = function()
        vim.opt_local.wrap = true
        vim.opt_local.linebreak = true
      end,
    })

    vim.api.nvim_create_user_command("FlutterRunExternal", function(opts)
      local root = vim.fs.root(0, { "pubspec.yaml", ".git" }) or vim.fn.getcwd()
      local flavor = opts.args ~= "" and "--flavor " .. opts.args or ""
      -- Ghostty on the Mac, foot on the Linux (wayland-lazy-setup) boxes
      local term = vim.fn.has("mac") == 1 and "ghostty" or "foot"
      vim.fn.jobstart({
        term,
        "-e",
        "sh",
        "-c",
        "cd " .. vim.fn.shellescape(root) .. " && flutter run " .. flavor .. "; exec $SHELL",
      }, { detach = true })
    end, { nargs = "?" })

    vim.keymap.set("n", "<leader>fr", "<cmd>FlutterRunExternal<cr>", { desc = "Flutter run (external terminal)" })
  end,
}
