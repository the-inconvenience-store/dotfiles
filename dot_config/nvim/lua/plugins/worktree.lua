return {
  {
    "ThePrimeagen/git-worktree.nvim",
    dependencies = { "nvim-lua/plenary.nvim", "nvim-telescope/telescope.nvim" },
    opts = {},
    config = function(_, opts)
      require("git-worktree").setup(opts)
      require("telescope").load_extension "git_worktree"
    end,
    keys = {
      {
        "<leader>wtc",
        function() require("telescope").extensions.git_worktree.create_git_worktree() end,
        desc = "Create Git worktree",
      },
      {
        "<leader>wts",
        function() require("telescope").extensions.git_worktree.git_worktrees() end,
        desc = "Switch Git worktree",
      },
      {
        "<leader>wtd",
        function()
          local lines = vim.fn.systemlist { "git", "worktree", "list", "--porcelain" }
          if vim.v.shell_error ~= 0 then
            vim.notify("Cannot list Git worktrees: " .. table.concat(lines, "\n"), vim.log.levels.ERROR)
            return
          end
          local paths = {}
          for _, line in ipairs(lines) do
            local path = line:match "^worktree (.+)$"
            if path then
              paths[#paths + 1] = path
            end
          end
          vim.ui.select(paths, { prompt = "Delete Git worktree:" }, function(path)
            if not path then return end
            vim.ui.select({ "No", "Yes" }, { prompt = "Delete " .. path .. "?" }, function(answer)
              if answer == "Yes" then
                require("git-worktree").delete_worktree(path)
              end
            end)
          end)
        end,
        desc = "Delete Git worktree (confirm)",
      },
    },
  },
}
