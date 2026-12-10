-- Lean Neovim setup: Grimoire 21-token palette (synced with shellf tokens.json), line numbers,
-- buffer tabs, 6-mode status bar, live keybind cheatsheet, fuzzy finder, alt-filled file tree,
-- hex colorizer, LSP/DAP, Obsidian Markdown, and treesitter via lazy.nvim.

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
o.fillchars = { eob = "·", vert = "│", horiz = "─", fold = "·" }

-- ---------------------------------------------------------------------------
-- Grimoire 21-token palette loader (reads shellf presentation/ui/tokens.json)
-- ---------------------------------------------------------------------------
-- BEGIN shellf colours (sync-themes.sh)
local FALLBACK_SCHEMES = {
  light = {
    ground = "#EAEAE7",
    surface = "#F3F3F0",
    recess = "#DEDED9",
    well = "#161412",
    wellInk = "#F3F3F0",
    alt = "#1F4BFF",
    altInk = "#F3F3F0",
    ink = "#191715",
    inkMuted = "#65605B",
    inkGhost = "#9A958E",
    line = "#C6C5C0",
    frame = "#A8A59E",
    accent = "#FF5A1F",
    accentInk = "#191715",
    critical = "#CC0055",
    criticalInk = "#FFFFFF",
    ok = "#2D7A43",
    warn = "#755900",
    notice = "#2256BB",
    magic = "#6D35B8",
    info = "#2B8A78",
    transparent = "#00000000",
  },
  dark = {
    ground = "#12100E",
    surface = "#1E1B19",
    recess = "#161412",
    well = "#0B0A08",
    wellInk = "#F3F3F0",
    alt = "#1F4BFF",
    altInk = "#F3F3F0",
    ink = "#F3F3F0",
    inkMuted = "#9E9890",
    inkGhost = "#6E6963",
    line = "#332F2B",
    frame = "#3E3934",
    accent = "#FF5A1F",
    accentInk = "#191715",
    critical = "#FF1E7A",
    criticalInk = "#FFFFFF",
    ok = "#7ED48E",
    warn = "#E1B850",
    notice = "#5C94FF",
    magic = "#C074FF",
    info = "#4CC9B0",
    transparent = "#00000000",
  },
}
-- END shellf colours

local function load_grimoire_palette(scheme)
  local mode = (scheme == "light") and "light" or "dark"
  -- Where shellf's tokens.json lives: an explicit override, else ask `shellf tokens` (the
  -- package or the dev shim knows; configs never name a path inside shellf's tree). Bounded
  -- to 500 ms; the palette above is the fallback.
  local function shellf_tokens()
    if vim.fn.executable("shellf") ~= 1 then return nil end
    local ok, res = pcall(function() return vim.system({ "shellf", "tokens" }, { text = true }):wait(500) end)
    if ok and res and res.code == 0 and res.stdout then return vim.trim(res.stdout) end
    return nil
  end
  -- Built by appending: a table literal with a leading nil would end ipairs at once.
  local candidates = {}
  for _, c in ipairs({ { vim.env.SHELLF_TOKENS }, { vim.env.SHELLF_TOKENS_PATH } }) do
    if c[1] then table.insert(candidates, c[1]) end
  end
  if #candidates == 0 then
    local found = shellf_tokens()
    if found then table.insert(candidates, found) end
  end
  for _, path in ipairs(candidates) do
    if path and path ~= "" and vim.uv.fs_stat(path) then
      local ok_read, lines = pcall(vim.fn.readfile, path)
      if ok_read then
        local ok_dec, data = pcall(vim.json.decode, table.concat(lines, "\n"))
        if ok_dec and data and data.schemes and data.schemes[mode] and data.schemes[mode].color then
          return vim.tbl_extend("force", FALLBACK_SCHEMES[mode], data.schemes[mode].color)
        end
      end
    end
  end
  return vim.deepcopy(FALLBACK_SCHEMES[mode])
end

-- A colour per mode, only from those whose hue means something and so stays apart on any wallpaper.
-- Not accent or alt: they are the picture's, and a green picture makes accent the green of insert.
local function build_lualine_theme(c)
  local base_b = { bg = c.recess, fg = c.ink }
  local base_c = { bg = c.surface, fg = c.inkMuted }
  return {
    normal   = { a = { bg = c.well, fg = c.wellInk, gui = "bold" },     b = base_b, c = base_c },
    insert   = { a = { bg = c.ok, fg = c.surface, gui = "bold" },     b = base_b, c = base_c },
    visual   = { a = { bg = c.magic, fg = c.surface, gui = "bold" },    b = base_b, c = base_c },
    command  = { a = { bg = c.warn, fg = c.surface, gui = "bold" }, b = base_b, c = base_c },
    replace  = { a = { bg = c.critical, fg = c.criticalInk, gui = "bold" }, b = base_b, c = base_c },
    terminal = { a = { bg = c.notice, fg = c.surface, gui = "bold" },   b = base_b, c = base_c },
    inactive = {
      a = { bg = c.recess, fg = c.inkGhost },
      b = { bg = c.recess, fg = c.inkGhost },
      c = { bg = c.surface, fg = c.inkGhost },
    },
  }
end

-- Set by the lualine spec below; apply_grimoire() re-runs it on a scheme change.
local grimoire_lualine_opts = nil
-- Likewise for bufferline, which keeps the colours it was set up with.
local grimoire_bufferline_opts = nil

local function apply_grimoire(scheme)
  local c = load_grimoire_palette(scheme or vim.o.background)
  vim.g.colors_name = "grimoire"
  local hl = function(group, opts) vim.api.nvim_set_hl(0, group, opts) end

  -- Core UI
  hl("Normal", { fg = c.ink, bg = c.ground })
  hl("NormalNC", { fg = c.ink, bg = c.ground })
  hl("NormalFloat", { fg = c.ink, bg = c.surface })
  hl("FloatBorder", { fg = c.frame, bg = c.surface })
  hl("FloatTitle", { fg = c.accent, bg = c.surface, bold = true })
  hl("WinSeparator", { fg = c.line, bg = c.ground })
  hl("EndOfBuffer", { fg = c.inkGhost, bg = c.ground })
  hl("SignColumn", { fg = c.inkGhost, bg = c.ground })
  hl("LineNr", { fg = c.inkGhost, bg = c.ground })
  hl("CursorLineNr", { fg = c.accent, bg = c.recess, bold = true })
  hl("CursorLine", { bg = c.recess })
  hl("ColorColumn", { bg = c.recess })
  hl("Visual", { bg = c.well, fg = c.wellInk })
  hl("Search", { bg = c.accent, fg = c.accentInk, bold = true })
  hl("IncSearch", { bg = c.well, fg = c.accent, bold = true })
  hl("MatchParen", { fg = c.accent, bg = c.recess, bold = true })
  hl("StatusLine", { fg = c.ink, bg = c.surface })
  hl("StatusLineNC", { fg = c.inkGhost, bg = c.recess })
  hl("Pmenu", { fg = c.ink, bg = c.surface })
  hl("PmenuSel", { fg = c.wellInk, bg = c.well, bold = true })
  hl("PmenuSbar", { bg = c.recess })
  hl("PmenuThumb", { bg = c.frame })
  hl("Directory", { fg = c.notice, bold = true })
  hl("Title", { fg = c.accent, bold = true })
  hl("ErrorMsg", { fg = c.critical, bold = true })
  hl("WarningMsg", { fg = c.warn, bold = true })

  -- Syntax & Treesitter (hue-faithful semantic mapping)
  hl("Comment", { fg = c.inkMuted, italic = true })
  hl("String", { fg = c.ok })
  hl("Character", { fg = c.ok })
  hl("Number", { fg = c.accent })
  hl("Boolean", { fg = c.accent, bold = true })
  hl("Float", { fg = c.accent })
  hl("Keyword", { fg = c.magic, bold = true })
  hl("Conditional", { fg = c.magic })
  hl("Repeat", { fg = c.magic })
  hl("Statement", { fg = c.magic })
  hl("Function", { fg = c.info, bold = true })
  hl("Identifier", { fg = c.ink })
  hl("Type", { fg = c.info })
  hl("Constant", { fg = c.accent })
  hl("Operator", { fg = c.inkMuted })
  hl("Delimiter", { fg = c.inkMuted })
  hl("PreProc", { fg = c.magic })
  hl("Special", { fg = c.accent })
  hl("@comment", { link = "Comment" })
  hl("@string", { link = "String" })
  hl("@number", { link = "Number" })
  hl("@boolean", { link = "Boolean" })
  hl("@keyword", { link = "Keyword" })
  hl("@function", { link = "Function" })
  hl("@function.call", { fg = c.info })
  hl("@type", { link = "Type" })
  hl("@variable", { fg = c.ink })
  hl("@variable.builtin", { fg = c.accent })
  hl("@property", { fg = c.ink })
  hl("@punctuation", { fg = c.inkMuted })

  -- Diagnostics & GitSigns (standard ┃ bars, semantic hues)
  hl("DiagnosticError", { fg = c.critical })
  hl("DiagnosticWarn", { fg = c.warn })
  hl("DiagnosticInfo", { fg = c.notice })
  hl("DiagnosticHint", { fg = c.inkMuted })
  hl("GitSignsAdd", { fg = c.ok, bg = c.ground })
  hl("GitSignsChange", { fg = c.warn, bg = c.ground })
  hl("GitSignsDelete", { fg = c.critical, bg = c.ground })

  -- NvimTree (<leader>e): hyper-accent `alt` fill with `altInk` foreground
  hl("NvimTreeNormal", { fg = c.altInk, bg = c.alt })
  hl("NvimTreeNormalNC", { fg = c.altInk, bg = c.alt })
  hl("NvimTreeEndOfBuffer", { fg = c.alt, bg = c.alt })
  hl("NvimTreeWinSeparator", { fg = c.frame, bg = c.alt })
  hl("NvimTreeRootFolder", { fg = c.altInk, bg = c.alt, bold = true })
  hl("NvimTreeFolderName", { fg = c.altInk, bg = c.alt, bold = true })
  hl("NvimTreeOpenedFolderName", { fg = c.altInk, bg = c.alt, bold = true })
  hl("NvimTreeEmptyFolderName", { fg = c.altInk, bg = c.alt })
  hl("NvimTreeFolderIcon", { fg = c.altInk, bg = c.alt })
  hl("NvimTreeIndentMarker", { fg = c.altInk, bg = c.alt })
  hl("NvimTreeCursorLine", { fg = c.accent, bg = c.well, bold = true })
  hl("NvimTreeGitDirty", { fg = c.accent, bg = c.alt, bold = true })
  hl("NvimTreeGitNew", { fg = c.ok, bg = c.alt, bold = true })
  hl("NvimTreeGitDeleted", { fg = c.critical, bg = c.alt, bold = true })
  hl("NvimTreeOffset", { fg = c.altInk, bg = c.alt, bold = true })

  -- Telescope (calm surface ground, sharp 1px single borders, well selection — NO alt fill)
  hl("TelescopeNormal", { fg = c.ink, bg = c.surface })
  hl("TelescopeBorder", { fg = c.frame, bg = c.surface })
  hl("TelescopePromptNormal", { fg = c.ink, bg = c.recess })
  hl("TelescopePromptBorder", { fg = c.frame, bg = c.recess })
  hl("TelescopePromptTitle", { fg = c.wellInk, bg = c.well, bold = true })
  hl("TelescopeResultsTitle", { fg = c.inkMuted, bg = c.surface, bold = true })
  hl("TelescopePreviewTitle", { fg = c.inkMuted, bg = c.surface, bold = true })
  hl("TelescopePromptPrefix", { fg = c.accent, bg = c.recess, bold = true })
  hl("TelescopeSelection", { fg = c.wellInk, bg = c.well, bold = true })
  hl("TelescopeSelectionCaret", { fg = c.accent, bg = c.well, bold = true })
  hl("TelescopeMatching", { fg = c.accent, bold = true })

  -- Which-Key & Blink.cmp
  hl("WhichKey", { fg = c.accent, bold = true })
  hl("WhichKeyGroup", { fg = c.info, bold = true })
  hl("WhichKeyDesc", { fg = c.ink })
  hl("WhichKeySeparator", { fg = c.inkGhost })
  hl("WhichKeyNormal", { fg = c.ink, bg = c.surface })
  hl("WhichKeyBorder", { fg = c.frame, bg = c.surface })
  hl("BlinkCmpMenu", { fg = c.ink, bg = c.surface })
  hl("BlinkCmpMenuBorder", { fg = c.frame, bg = c.surface })
  hl("BlinkCmpMenuSelection", { fg = c.wellInk, bg = c.well, bold = true })
  hl("BlinkCmpDoc", { fg = c.ink, bg = c.surface })
  hl("BlinkCmpDocBorder", { fg = c.frame, bg = c.surface })

  -- Alpha splash
  hl("AlphaHeader", { fg = c.accent, bold = true })
  hl("AlphaButtons", { fg = c.ink })
  hl("AlphaShortcut", { fg = c.accent, bold = true })
  hl("AlphaFooter", { fg = c.inkMuted, italic = true })

  -- Render-Markdown headings
  hl("RenderMarkdownH1Bg", { fg = c.wellInk, bg = c.well, bold = true })
  hl("RenderMarkdownH2Bg", { fg = c.accent, bg = c.recess, bold = true })
  hl("RenderMarkdownH3Bg", { fg = c.info, bg = c.recess, bold = true })
  hl("RenderMarkdownDash", { fg = c.line })

  -- Live-refresh lualine if already loaded. Re-run the full setup: setup() with only a
  -- theme would reset the custom sections below to lualine's defaults.
  local ok_ll, lualine = pcall(require, "lualine")
  if ok_ll and grimoire_lualine_opts then
    lualine.setup(grimoire_lualine_opts(c))
  end
  local ok_bl, bufferline = pcall(require, "bufferline")
  if ok_bl and grimoire_bufferline_opts then
    bufferline.setup(grimoire_bufferline_opts(c))
  end
  return c
end

-- 5-tick Grimoire scroll progress gauge for lualine
local function grimoire_scroll_gauge()
  local cur = vim.fn.line(".")
  local total = math.max(1, vim.fn.line("$"))
  local ratio = cur / total
  local lit = math.max(1, math.min(5, math.ceil(ratio * 5)))
  return string.rep("▪", lit) .. string.rep("▫", 5 - lit)
end

-- Core keybinds
local map = vim.keymap.set
map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
map("n", "<leader>w", "<cmd>w<CR>", { desc = "Save file" })
map("n", "<leader>q", "<cmd>q<CR>", { desc = "Quit window" })
map("n", "<leader>rn", function() vim.opt.relativenumber = not vim.opt.relativenumber:get() end, { desc = "Toggle relative line numbers" })
map("n", "<leader>ut", function()
  vim.o.background = (vim.o.background == "dark") and "light" or "dark"
  apply_grimoire(vim.o.background)
end, { desc = "Toggle Grimoire light/dark theme" })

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
    config = function()
      grimoire_bufferline_opts = function(c) return {
        options = {
          mode = "buffers",
          themable = false, -- true would keep the old colours when setup re-runs on a scheme change
          diagnostics = "nvim_lsp",
          show_buffer_close_icons = true,
          show_close_icon = false,
          separator_style = "thin",
          indicator = { icon = "▎", style = "icon" },
          offsets = {
            {
              filetype = "NvimTree",
              text = "EXPLORER",
              text_align = "left",
              highlight = "NvimTreeOffset",
              separator = true,
            },
          },
        },
        highlights = {
          fill = { bg = c.recess },
          background = { fg = c.inkMuted, bg = c.recess },
          buffer_selected = { fg = c.wellInk, bg = c.well, bold = true, italic = false },
          indicator_selected = { fg = c.accent, bg = c.well },
          separator = { fg = c.line, bg = c.recess },
          separator_selected = { fg = c.line, bg = c.well },
          close_button = { fg = c.inkGhost, bg = c.recess },
          close_button_selected = { fg = c.wellInk, bg = c.well },
          modified = { fg = c.warn, bg = c.recess },
          modified_selected = { fg = c.accent, bg = c.well },
        },
      } end
      require("bufferline").setup(grimoire_bufferline_opts(load_grimoire_palette(vim.o.background)))
    end,
  },

  -- Bottom status bar (all 6 modes, standard git branch , 5-tick scroll gauge)
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      -- Stored so apply_grimoire() can re-run the whole setup on a scheme change.
      grimoire_lualine_opts = function(c) return {
        options = {
          theme = build_lualine_theme(c),
          component_separators = { left = "│", right = "│" },
          section_separators = { left = "", right = "" },
          globalstatus = true,
        },
        sections = {
          lualine_a = {
            {
              "mode",
              fmt = function(str)
                local icons = {
                  NORMAL = "✦", INSERT = "◆", VISUAL = "◈", ["V-LINE"] = "◈", ["V-BLOCK"] = "◈",
                  COMMAND = "❯", REPLACE = "✕", TERMINAL = "○",
                }
                return (icons[str] or "✦") .. " " .. str
              end,
            },
          },
          lualine_b = {
            { "branch", icon = "" },
            "diff",
            "diagnostics",
          },
          lualine_c = { { "filename", path = 1 } },
          lualine_x = { "filetype" },
          lualine_y = { grimoire_scroll_gauge },
          lualine_z = { "location" },
        },
      } end
      require("lualine").setup(grimoire_lualine_opts(load_grimoire_palette(vim.o.background)))
    end,
  },

  -- Live keybind popup & cheatsheet (<Space> pause or <Space>?)
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      delay = 250,
      win = { border = "single" },
      spec = {
        { "<leader>f", group = "Find (files / grep / buffers)" },
        { "<leader>b", group = "Buffers (open files)" },
        { "<leader>t", group = "Tabs" },
        { "<leader>c", group = "Code / LSP" },
        { "<leader>d", group = "Debug (DAP)" },
        { "<leader>g", group = "Git" },
        { "<leader>u", group = "UI / Toggles" },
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

  -- Fuzzy finder (sharp 1px single borders, calm surface ground)
  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    opts = {
      defaults = {
        prompt_prefix = "✦ ",
        selection_caret = "▸ ",
        borderchars = { "─", "│", "─", "│", "┌", "┐", "┘", "└" },
        layout_config = { prompt_position = "top" },
        sorting_strategy = "ascending",
      },
    },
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

  -- Inline git diff markers in the gutter (standard ┃ bars), hunk navigation, and line blame
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      signs = {
        add          = { text = "┃" },
        change       = { text = "┃" },
        delete       = { text = "▁" },
        topdelete    = { text = "▔" },
        changedelete = { text = "┃" },
        untracked    = { text = "┆" },
      },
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

  -- Sidebar file explorer (<leader>e), filled with hyper-accent `alt`
  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      require("nvim-tree").setup({
        view = { width = 30 },
        renderer = {
          group_empty = true,
          indent_markers = { enable = true },
        },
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

  -- Fast autocompletion (sharp 1px single borders)
  {
    "saghen/blink.cmp",
    version = "1.*",
    opts = {
      keymap = { preset = "default" }, -- Ctrl+y accept, Ctrl+n/p navigate
      sources = { default = { "lsp", "path", "buffer" } },
      completion = {
        menu = { border = "single" },
        documentation = {
          auto_show = true,
          window = { border = "single" },
        },
      },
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
    opts = {
      heading = { sign = false, icons = { "I · ", "II · ", "III · ", "IV · ", "V · ", "VI · " } },
    },
  },

  -- Custom Grimoire startup splash screen (dithered braille astrolabe)
  {
    "goolord/alpha-nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local alpha = require("alpha")
      local dashboard = require("alpha.themes.dashboard")

      dashboard.section.header.val = {
        "              ⣀⣤⣶⣶⣶⣶⣤⣀              ",
        "          ⣠⣾⠟⠋⠁  ┃  ⠈⠙⠻⣷⣄          ",
        "        ⣰⡿⠁  ⢀⣠⣴⣾⣿⣿⣷⣦⣄⡀  ⠈⢿⣆        ",
        "       ⣾⠇  ⣠⣾⠟⠉  ✦  ⠉⠻⣷⣄  ⠸⣷       ",
        "      ⢸⡇  ⣼⠏   ╭───┼───╮   ⠹⣧  ⢸⡇      ",
        "  ━━━━╋━━━⢸⡇━━━━┤   ◈   ├━━━━⢸⡇━━━╋━━━━  ",
        "      ⢸⡇  ⢻⣆   ╰───┼───╯   ⣰⡟  ⢸⡇      ",
        "       ⢿⣆  ⠙⣷⣄  ✦  ⣠⣾⠋  ⣰⡿       ",
        "        ⠹⣷⡀  ⠈⠙⠿⣿⣿⠿⠋⠁  ⢀⣾⠏        ",
        "          ⠙⢿⣦⣀  ┃  ⣀⣴⡿⠋          ",
        "              ⠉⠛⠿⠿⠿⠿⠛⠉              ",
        "            C O D E X · N V I M            ",
      }
      dashboard.section.header.opts.hl = "AlphaHeader"

      dashboard.section.buttons.val = {
        dashboard.button("f", "✦  Find file", "<cmd>Telescope find_files<CR>"),
        dashboard.button("g", "✦  Live grep", "<cmd>Telescope live_grep<CR>"),
        dashboard.button("r", "✦  Recent files", "<cmd>Telescope oldfiles<CR>"),
        dashboard.button("e", "✦  File tree", "<cmd>NvimTreeToggle<CR>"),
        dashboard.button("c", "✦  Edit init.lua", "<cmd>e $MYVIMRC<CR>"),
        dashboard.button("q", "✦  Quit", "<cmd>qa<CR>"),
      }
      dashboard.section.footer.val = "00 · GRIMOIRE · 21 TOKENS"
      dashboard.section.footer.opts.hl = "AlphaFooter"

      alpha.setup(dashboard.opts)
    end,
  },
})

-- Apply Grimoire palette after plugins initialize & keep synced on background switch
apply_grimoire(vim.o.background)
vim.api.nvim_create_autocmd("OptionSet", {
  pattern = "background",
  callback = function() apply_grimoire(vim.v.option_new) end,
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
