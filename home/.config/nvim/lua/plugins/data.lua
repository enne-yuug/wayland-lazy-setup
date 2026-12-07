-- Looking at data without leaving the editor.
return {
  {
    -- Aligned columns for CSV/TSV buffers you already have open.
    -- For real exploration (sort, filter, frequency tables) use VisiData:
    -- `vd file.csv`, or <leader>rd on a live DataFrame.
    "hat0uma/csvview.nvim",
    ft = { "csv", "tsv" },
    cmd = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle" },
    opts = {
      parser = { comments = { "#", "//" } },
      view = { display_mode = "border" },
    },
    config = function(_, opts)
      require("csvview").setup(opts)
      -- Auto-enable on CSV buffers; the toggle lives in LazyVim's <leader>u
      -- UI group rather than under <leader>r.
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "csv", "tsv" },
        callback = function()
          vim.cmd("CsvViewEnable")
        end,
      })
      Snacks.toggle({
        name = "CSV View",
        get = function()
          return require("csvview").is_enabled(0)
        end,
        set = function()
          vim.cmd("CsvViewToggle")
        end,
      }):map("<leader>uC")
    end,
  },
}
