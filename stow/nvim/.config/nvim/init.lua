-- Lean Neovim setup: line numbers, buffer tabs, bottom status bar, live keybind cheatsheet,
-- fuzzy finder, and treesitter via lazy.nvim.

vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Core editor options
local o = vim.opt
o.number = true
o.relativenumber = true
o.mouse = "a"
o.clipboard = "unnamedplus"
o.termguicolors = true
o.signcolumn = "yes"
o.cursorline = true
o.ignorecase = true
o.smartcase = true
o.undofile = true
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.splitright = true
o.splitbelow = true
o.updatetime = 250
o.timeoutlen = 300

-- Core keybinds
local map = vim.keymap.set
map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
map("n", "<leader>w", "<cmd>w<CR>", { desc = "Save file" })
map("n", "<leader>q", "<cmd>q<CR>", { desc = "Quit window" })
map("n", "<leader>rn", function() vim.opt.relativenumber = not vim.opt.relativenumber:get() end, { desc = "Toggle relative line numbers" })

-- Buffer / tab navigation
map("n", "<S-h>", "<cmd>bprevious<CR>", { desc = "Previous file tab" })
map("n", "<S-l>", "<cmd>bnext<CR>", { desc = "Next file tab" })
map("n", "<leader>bd", "<cmd>bdelete<CR>", { desc = "Close current file" })
map("n", "<leader>tn", "<cmd>tabnew<CR>", { desc = "New layout tab" })

-- Split navigation
map("n", "<C-h>", "<C-w>h", { desc = "Focus left split" })
map("n", "<C-j>", "<C-w>j", { desc = "Focus lower split" })
map("n", "<C-k>", "<C-w>k", { desc = "Focus upper split" })
map("n", "<C-l>", "<C-w>l", { desc = "Focus right split" })

-- Bootstrap lazy.nvim automatically on first launch
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  -- Top tab bar for open files (buffers)
  {
    "akinsho/bufferline.nvim",
    version = "*",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      options = {
        mode = "buffers",
        diagnostics = false,
        show_buffer_close_icons = true,
        show_close_icon = false,
        separator_style = "thin",
      },
    },
  },

  -- Bottom status bar (mode, git branch, file, filetype, position)
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      options = {
        theme = "auto",
        component_separators = "|",
        section_separators = "",
      },
    },
  },

  -- Live keybind popup & cheatsheet (<Space> pause or <Space>?)
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      delay = 250,
      spec = {
        { "<leader>f", group = "Find (files / grep / buffers)" },
        { "<leader>b", group = "Buffers (open files)" },
        { "<leader>t", group = "Tabs" },
      },
    },
    keys = {
      {
        "<leader>?",
        function() require("which-key").show({ global = true }) end,
        desc = "Keybind cheatsheet",
      },
    },
  },

  -- Fuzzy finder (Ctrl+P / live grep equivalent)
  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>ff", "<cmd>Telescope find_files<CR>", desc = "Find files" },
      { "<leader>fg", "<cmd>Telescope live_grep<CR>", desc = "Search text in repo" },
      { "<leader>fb", "<cmd>Telescope buffers<CR>", desc = "Switch open file" },
      { "<leader>fh", "<cmd>Telescope help_tags<CR>", desc = "Neovim help" },
    },
  },

  -- Modern syntax highlighting
  {
    "nvim-treesitter/nvim-treesitter",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      local ts = require("nvim-treesitter")
      ts.setup()
      ts.install({"c", "cpp", "python", "toml", "yaml", "java", "rust", "lua", "vim", "vimdoc", "javascript", "json", "bash", "markdown", "qmljs", "css", "html"})
      vim.api.nvim_create_autocmd("FileType", {
        callback = function() pcall(vim.treesitter.start) end,
      })
    end,
  },
})
