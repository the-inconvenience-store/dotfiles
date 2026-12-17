return {
  {
    "hat0uma/csvview.nvim",
    ---@module "csvview"
    ---@type CsvView.Options
    opts = {
      parser = { comments = { "#", "//" } },
      view = {
        display_mode = "border",
      },
      keymaps = {
        textobject_field_inner = { "if", mode = { "o", "x" } },
        textobject_field_outer = { "af", mode = { "o", "x" } },
        jump_next_field_end = { "<Tab>", mode = { "n", "v" } },
        jump_prev_field_end = { "<S-Tab>", mode = { "n", "v" } },
        jump_next_row = { "<Enter>", mode = { "n", "v" } },
        jump_prev_row = { "<S-Enter>", mode = { "n", "v" } },
      },
    },
    ft = { "csv", "tsv" },
    cmd = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle", "CsvViewInfo" },
    config = function(_, opts)
      local csvview = require "csvview"
      csvview.setup(opts)

      local group = vim.api.nvim_create_augroup("CsvViewAutoEnable", { clear = true })
      vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = { "csv", "tsv" },
        callback = function(args)
          if not csvview.is_enabled(args.buf) then
            csvview.enable(args.buf)
          end
        end,
      })

      local cur = vim.api.nvim_get_current_buf()
      local ft = vim.bo[cur].filetype
      if (ft == "csv" or ft == "tsv") and not csvview.is_enabled(cur) then
        csvview.enable(cur)
      end
    end,
  },
}
