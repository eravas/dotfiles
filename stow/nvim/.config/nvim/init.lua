-- Lean Neovim setup: line numbers, buffer tabs, bottom status bar, live keybind cheatsheet,
-- fuzzy finder, file tree, hex colorizer, LSP/DAP, Obsidian Markdown, and treesitter via lazy.nvim.

vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Core editor options
local o = vim.opt
o.showmode = false -- lualine already shows the current mode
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
        diagnostics = "nvim_lsp",
        show_buffer_close_icons = true,
        show_close_icon = false,
        separator_style = "thin",
        offsets = {
          { filetype = "NvimTree", text = "Explorer", highlight = "Directory", separator = true },
        },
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
        { "<leader>c", group = "Code / LSP" },
        { "<leader>d", group = "Debug (DAP)" },
        { "<leader>g", group = "Git" },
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
      ts.install({
        "c", "cpp", "python", "toml", "yaml", "java", "rust", "lua", "vim", "vimdoc",
        "javascript", "json", "bash", "markdown", "markdown_inline", "qmljs", "css", "html",
      })
      vim.api.nvim_create_autocmd("FileType", {
        callback = function() pcall(vim.treesitter.start) end,
      })
    end,
  },
  -- Inline git diff markers in the gutter, hunk navigation, and line blame
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      on_attach = function(bufnr)
        local gs = require("gitsigns")
        local function bmap(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
        end

        -- Jump between git changes
        bmap("n", "]h", function() gs.nav_hunk("next") end, "Next git hunk")
        bmap("n", "[h", function() gs.nav_hunk("prev") end, "Previous git hunk")

        -- Inspect, revert, or blame changes
        bmap("n", "<leader>gp", gs.preview_hunk, "Preview git hunk")
        bmap("n", "<leader>gr", gs.reset_hunk, "Reset git hunk")
        bmap("n", "<leader>gb", function() gs.blame_line({ full = true }) end, "Git blame line")
      end,
    },
  },

  -- Format-on-save and manual formatting (<Space>cf)
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
      {
        "<leader>cf",
        function() require("conform").format({ async = true }) end,
        mode = { "n", "v" },
        desc = "Format buffer / selection",
      },
    },
    opts = {
      formatters_by_ft = {
        c = { "clang-format" },
        cpp = { "clang-format" },
        python = { "ruff_fix", "ruff_format" },
        rust = { "rustfmt" },
        lua = { "stylua" },
      },
      default_format_opts = {
        lsp_format = "fallback", -- uses jdtls / active LSP if no CLI formatter is found
      },
      format_on_save = {
        timeout_ms = 500,
      },
    },
  },

  -- Auto-close brackets, parens, and quotes (integrates natively with blink.cmp)
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {
      check_ts = true, -- uses your installed treesitter parsers to skip strings/comments
    },
  },
  -- Distraction-free centered writing mode (<Space>z)
  {
    "folke/zen-mode.nvim",
    cmd = "ZenMode",
    keys = {
      { "<leader>z", "<cmd>ZenMode<CR>", desc = "Toggle Zen Mode" },
    },
    opts = {
      window = {
        width = 85,
        options = {
          number = false,
          relativenumber = false,
          signcolumn = "no",
          cursorline = false,
        },
      },
      plugins = {
        options = {
          enabled = true,
          ruler = false,
          showcmd = false,
          laststatus = 0, -- hides lualine while writing
        },
      },
    },
  },

  -- Sidebar file explorer (VS Code / Obsidian style)
  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      require("nvim-tree").setup({
        view = { width = 30 },
        renderer = { group_empty = true },
        filters = { dotfiles = false },
      })
      vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle file tree" })
    end,
  },

  -- Live hex / RGB / HSL color highlighting
  {
    "brenoprata10/nvim-highlight-colors",
    opts = {
      render = "background",
      enable_hex = true,
      enable_short_hex = true,
      enable_rgb = true,
      enable_hsl = true,
    },
  },

  -- Fast autocompletion (LSP symbols + Obsidian [[wikilinks]])
  {
    "saghen/blink.cmp",
    version = "1.*",
    opts = {
      keymap = { preset = "default" }, -- Ctrl+y accept, Ctrl+n/p navigate
      sources = { default = { "lsp", "path", "buffer" } },
    },
  },

  -- LSP servers (RP2350 C/C++, Python, Java, Obsidian Markdown)
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      "williamboman/mason.nvim",
      "williamboman/mason-lspconfig.nvim",
      "saghen/blink.cmp",
    },
    config = function()
      require("mason").setup()
      require("mason-lspconfig").setup({
        ensure_installed = { "clangd", "basedpyright", "ruff", "jdtls", "markdown_oxide" },
      })

      local capabilities = require("blink.cmp").get_lsp_capabilities()

      vim.lsp.config("clangd", {
        capabilities = capabilities,
        cmd = { "clangd", "--background-index", "--query-driver=/usr/bin/arm-none-eabi-*" },
      })

      vim.lsp.config("markdown_oxide", {
        capabilities = vim.tbl_deep_extend("force", capabilities, {
          workspace = { didChangeWatchedFiles = { dynamicRegistration = true } },
        }),
      })

      for _, server in ipairs({ "basedpyright", "ruff", "jdtls" }) do
        vim.lsp.config(server, { capabilities = capabilities })
      end

      vim.lsp.enable({ "clangd", "basedpyright", "ruff", "jdtls", "markdown_oxide" })

      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(ev)
          local opts = { buffer = ev.buf }
          vim.keymap.set("n", "gd", vim.lsp.buf.definition, vim.tbl_extend("force", opts, { desc = "Go to definition / wikilink" }))
          vim.keymap.set("n", "gr", vim.lsp.buf.references, vim.tbl_extend("force", opts, { desc = "Find references / backlinks" }))
          vim.keymap.set("n", "K", vim.lsp.buf.hover, vim.tbl_extend("force", opts, { desc = "Hover docs / preview" }))
          vim.keymap.set("n", "<leader>cr", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "Rename symbol / note" }))
          vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "Code action" }))
        end,
      })
    end,
  },

  -- RP2350 Debugger (OpenOCD + gdb)
  {
    "mfussenegger/nvim-dap",
    dependencies = { "rcarriga/nvim-dap-ui", "nvim-neotest/nvim-nio" },
    config = function()
      local dap = require("dap")
      local dapui = require("dapui")
      dapui.setup()

      dap.listeners.after.event_initialized["dapui_config"] = function() dapui.open() end
      dap.listeners.before.event_terminated["dapui_config"] = function() dapui.close() end
      dap.listeners.before.event_exited["dapui_config"] = function() dapui.close() end

      dap.adapters.gdb_arm = {
        type = "executable",
        command = "gdb",
        args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
      }

      dap.configurations.c = {
        {
          name = "Attach to RP2350 (OpenOCD :3333)",
          type = "gdb_arm",
          request = "attach",
          target = "localhost:3333",
          program = function()
            return vim.fn.input("Path to .elf: ", vim.fn.getcwd() .. "/build/", "file")
          end,
          cwd = "${workspaceFolder}",
        },
      }
      dap.configurations.cpp = dap.configurations.c

      vim.keymap.set("n", "<F5>", dap.continue, { desc = "Debug: Start/Continue" })
      vim.keymap.set("n", "<F10>", dap.step_over, { desc = "Debug: Step Over" })
      vim.keymap.set("n", "<F11>", dap.step_into, { desc = "Debug: Step Into" })
      vim.keymap.set("n", "<leader>db", dap.toggle_breakpoint, { desc = "Toggle breakpoint" })
    end,
  },

  -- Obsidian-style inline Markdown rendering
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
    opts = {},
  },

-- Custom startup splash screen
  {
    "goolord/alpha-nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local alpha = require("alpha")
      local dashboard = require("alpha.themes.dashboard")

      -- Replace this with any ASCII art you like
      dashboard.section.header.val = {
        "                                                     ",
        "  ███╗   ██╗███████╗ ██████╗ ██╗   ██╗██╗███╗   ███╗ ",
        "  ████╗  ██║██╔════╝██╔═══██╗██║   ██║██║████╗ ████║ ",
        "  ██╔██╗ ██║█████╗  ██║   ██║██║   ██║██║██╔████╔██║ ",
        "  ██║╚██╗██║██╔══╝  ██║   ██║╚██╗ ██╔╝██║██║╚██╔╝██║ ",
        "  ██║ ╚████║███████╗╚██████╔╝ ╚████╔╝ ██║██║ ╚═╝ ██║ ",
        "  ╚═╝  ╚═══╝╚══════╝ ╚═════╝   ╚═══╝  ╚═╝╚═╝     ╚═╝ ",
        "                                                     ",
      }

      -- Quick-action buttons wired to your existing Telescope & NvimTree setup
      dashboard.section.buttons.val = {
        dashboard.button("f", "  Find file", "<cmd>Telescope find_files<CR>"),
        dashboard.button("g", "  Live grep", "<cmd>Telescope live_grep<CR>"),
        dashboard.button("r", "  Recent files", "<cmd>Telescope oldfiles<CR>"),
        dashboard.button("e", "  File tree", "<cmd>NvimTreeToggle<CR>"),
        dashboard.button("c", "  Edit init.lua", "<cmd>e $MYVIMRC<CR>"),
        dashboard.button("q", "  Quit", "<cmd>qa<CR>"),
      }

      alpha.setup(dashboard.opts)
    end,
  },
})

-- Remind if a CMake project is missing compile_commands.json
local warned_roots = {}
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "c", "cpp" },
  callback = function(ev)
    local root = vim.fs.root(ev.buf, "CMakeLists.txt")
    if not root or warned_roots[root] then return end

    local has_db = vim.uv.fs_stat(root .. "/compile_commands.json")
      or vim.uv.fs_stat(root .. "/build/compile_commands.json")

    if not has_db then
      warned_roots[root] = true
      vim.notify(
        "Missing compile_commands.json — run `cmake -B build` for clangd",
        vim.log.levels.WARN
      )
    end
  end,
})

-- Prose-friendly wrapping and spellcheck for Markdown / Obsidian notes
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
    vim.opt_local.spell = true
    vim.opt_local.spelllang = "en_ca"
  end,
})
vim.keymap.set("n", "<leader>us", "<cmd>setlocal spell!<CR>", { desc = "Toggle spellcheck" })
