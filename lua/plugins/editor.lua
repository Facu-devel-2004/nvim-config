return {
  {
    "nvim-telescope/telescope.nvim",
    cmd = "Telescope",
    dependencies = {
      "nvim-telescope/telescope-file-browser.nvim",
      {
        "nvim-telescope/telescope-fzf-native.nvim",
        build = "make",
      },
    },
    opts = {
      extensions = {
        fzf = {
          fuzzy = true,
          override_generic_sorter = true,
          override_file_sorter = true,
          case_mode = "smart_case",
        },
      },
    },
    config = function(_, opts)
      local telescope = require("telescope")
      telescope.setup(opts)
      pcall(telescope.load_extension, "fzf")
      pcall(telescope.load_extension, "file_browser")
    end,
    keys = {
      {
        "<leader>pp",
        function()
          require("telescope.builtin").git_files({ show_untracked = true })
        end,
        desc = "Telescope Git Files",
      },
      {
        "<leader>pe",
        function()
          require("telescope.builtin").buffers()
        end,
        desc = "Telescope Buffers",
      },
      {
        "<leader>pf",
        function()
          require("telescope.builtin").find_files()
        end,
        desc = "Telescope Find Files",
      },
      {
        "<leader>ph",
        function()
          require("telescope.builtin").help_tags()
        end,
        desc = "Telescope Help",
      },
      {
        "<leader>pb",
        function()
          require("telescope").extensions.file_browser.file_browser({ path = "%:h:p", select_buffer = true })
        end,
        desc = "Telescope File Browser",
      },
      {
        "<leader>gs",
        function()
          require("telescope.builtin").git_status()
        end,
        desc = "Telescope Git Status",
      },
      {
        "<leader>gc",
        function()
          require("telescope.builtin").git_bcommits()
        end,
        desc = "Telescope Git Buffer Commits",
      },
      {
        "<leader>gR",
        function()
          require("telescope.builtin").git_branches()
        end,
        desc = "Telescope Git Branches",
      },
      {
        "<leader>rp",
        function()
          local plugins_dir = vim.fn.stdpath("config") .. "/lua/plugins"
          require("telescope.builtin").find_files({
            prompt_title = "Plugins",
            cwd = plugins_dir,
            attach_mappings = function(_, map)
              local actions = require("telescope.actions")
              local action_state = require("telescope.actions.state")
              map("i", "<c-y>", function(prompt_bufnr)
                local new_plugin = action_state.get_current_line()
                actions.close(prompt_bufnr)
                if new_plugin ~= "" then
                  vim.cmd("edit " .. vim.fn.fnameescape(plugins_dir .. "/" .. new_plugin .. ".lua"))
                end
              end)
              return true
            end,
          })
        end,
        desc = "Telescope Plugins Config",
      },
    },
  },
  {
    "stevearc/aerial.nvim",
    branch = "nvim-0.11",
  },
  {
    "folke/todo-comments.nvim",
    opts = {
      merge_keywords = true,
      keywords = {
        DONE = { icon = " ", color = "hint", alt = { "LISTO", "HECHO" } },
      },
    },
  },
  {
    "folke/snacks.nvim",
    keys = {
      { "<leader>gs", false },
    },
  },
  {
    "gbprod/yanky.nvim",
    keys = {
      { "<leader>p", false, mode = { "n", "x" } },
      {
        "<leader>sy",
        function()
          if LazyVim.pick.picker.name == "telescope" then
            require("telescope").extensions.yank_history.yank_history({})
          elseif LazyVim.pick.picker.name == "snacks" then
            Snacks.picker.yanky()
          else
            vim.cmd([[YankyRingHistory]])
          end
        end,
        mode = { "n", "x" },
        desc = "Open Yank History",
      },
    },
  },
  {
    "kristijanhusak/vim-dadbod-ui",
    keys = {
      { "<leader>D", false },
    },
  },
}
