return {
  {
    "loctvl842/monokai-pro.nvim",
    name = "monokai-pro",
    lazy = false,
    priority = 1000,
    opts = {
      transparent_background = true,
      filter = "classic",
    },
    config = function(_, opts)
      require("monokai-pro").setup(opts)
      -- By name: newer monokai-pro.nvim makes plain "monokai-pro" mean the
      -- "pro" filter whatever opts.filter says, which looks nothing like
      -- the Mac. "monokai-pro-classic" is classic on old and new versions.
      vim.cmd.colorscheme("monokai-pro-classic")

      local c = {
        red = "#F92672",
        green = "#A6E22E",
        yellow = "#E6DB74",
        blue = "#66D9EF",
        purple = "#AE81FF",
        cyan = "#66D9EF",
        white = "#F8F8F2",
        comment = "#75715E",
        orange = "#FD971F",
        indent = "#3C3D34",
      }

      local hl = vim.api.nvim_set_hl

      -- Faint panel background for floats / snacks windows (explorer + pickers).
      -- The editor body stays fully transparent (Normal has no bg); these get a
      -- subtle dark bg which, combined with Ghostty's `background-opacity-cells`,
      -- renders slightly *less* transparent than the rest. Darken/lighten to taste.
      local panel_bg = "#1f201b"

      local function apply_monokai()
        -- Snacks explorer + picker (leader+leader menu) backgrounds
        hl(0, "NormalFloat", { bg = panel_bg })
        hl(0, "SnacksNormal", { bg = panel_bg })
        hl(0, "SnacksNormalNC", { bg = panel_bg })
        -- Bufferline tab bar
        hl(0, "BufferLineBufferSelected", { fg = c.white, bold = true })
        hl(0, "BufferLineBufferVisible", { fg = c.comment })
        hl(0, "BufferLineBuffer", { fg = c.comment })
        hl(0, "BufferLineModifiedSelected", { fg = c.green })
        hl(0, "BufferLineModified", { fg = c.orange })

        -- Indent guides (snacks.indent): color them like the background so they
        -- stay opaque but blend away instead of drawing loud vertical lines.
        hl(0, "SnacksIndent", { fg = c.indent })
        hl(0, "SnacksIndentScope", { fg = c.orange })

        -- Base vim groups
        hl(0, "Comment", { fg = c.comment, italic = true })
        hl(0, "Keyword", { fg = c.red })
        hl(0, "Function", { fg = c.green })
        hl(0, "String", { fg = c.yellow })
        hl(0, "Number", { fg = c.purple })
        hl(0, "Type", { fg = c.cyan })
        hl(0, "Identifier", { fg = c.white })
        hl(0, "Constant", { fg = c.purple })
        hl(0, "Operator", { fg = c.red })

        -- Comments
        hl(0, "@comment", { fg = c.comment, italic = true })

        -- Keywords / control flow → red
        hl(0, "@keyword", { fg = c.red })
        hl(0, "@keyword.function", { fg = c.red })
        hl(0, "@keyword.return", { fg = c.red })
        hl(0, "@keyword.conditional", { fg = c.red })
        hl(0, "@keyword.repeat", { fg = c.red })
        hl(0, "@keyword.storage", { fg = c.red })
        hl(0, "@keyword.type", { fg = c.red })
        hl(0, "@keyword.operator", { fg = c.red })
        hl(0, "@keyword.directive", { fg = c.red })
        hl(0, "@keyword.directive.define", { fg = c.red })
        hl(0, "@preproc", { fg = c.red })
        hl(0, "@include", { fg = c.red })
        hl(0, "@storageclass", { fg = c.red })

        -- Operators → red
        hl(0, "@operator", { fg = c.red })

        -- Types → cyan
        hl(0, "@type", { fg = c.cyan })
        hl(0, "@type.builtin", { fg = c.cyan })
        hl(0, "@type.qualifier", { fg = c.red })

        -- Functions → green
        hl(0, "@function", { fg = c.green })
        hl(0, "@function.call", { fg = c.green })
        hl(0, "@function.builtin", { fg = c.green })
        hl(0, "@function.macro", { fg = c.green })
        hl(0, "@method", { fg = c.green })
        hl(0, "@method.call", { fg = c.green })

        -- Strings / numbers / constants
        hl(0, "@string", { fg = c.yellow })
        hl(0, "@string.escape", { fg = c.red })
        hl(0, "@number", { fg = c.purple })
        hl(0, "@float", { fg = c.purple })
        hl(0, "@boolean", { fg = c.purple })
        hl(0, "@constant", { fg = c.purple })
        hl(0, "@constant.builtin", { fg = c.purple })
        hl(0, "@constant.macro", { fg = c.purple })

        -- Variables
        hl(0, "@variable", { fg = c.white })
        hl(0, "@variable.builtin", { fg = c.orange })
        hl(0, "@variable.parameter", { fg = c.orange })
        hl(0, "@parameter", { fg = c.orange })
        hl(0, "@variable.member", { fg = c.white })
        hl(0, "@field", { fg = c.white })
        hl(0, "@property", { fg = c.white })

        -- Punctuation
        hl(0, "@punctuation.bracket", { fg = c.white })
        hl(0, "@punctuation.delimiter", { fg = c.white })

        -- C-specific
        hl(0, "@keyword.import.c", { fg = c.red })
        hl(0, "@type.builtin.c", { fg = c.cyan })
        hl(0, "@lsp.typemod.type.defaultLibrary.c", { fg = c.cyan })
        hl(0, "@character.printf", { fg = c.orange })

        -- Clear LSP comment semantic token so treesitter highlights show through
        hl(0, "@lsp.type.comment", {})
        hl(0, "@lsp.type.comment.c", {})
      end

      vim.schedule(apply_monokai)

      vim.api.nvim_create_autocmd("ColorScheme", {
        callback = function()
          vim.schedule(apply_monokai)
        end,
      })
    end,
  },

  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "monokai-pro-classic",
    },
  },
}
