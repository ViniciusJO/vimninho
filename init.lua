-- TODO: fix
--    - dap
--    - proper lsp

vim.opt.termguicolors = true

require("utils")
require("vim_utils")
require("options")
require("keymaps")
require("autocmds")
require("float_terminal")

vim.keymap.set({ 'n' }, '<leader>ç', ':r!~/.scripts/today.sh nvim<cr>', { desc = 'Today', noremap = true, silent = true })
vim.keymap.set({ 'n' }, '<leader>Ç', ':r!~/.scripts/today.sh nvim_full<cr>', { desc = 'Today', noremap = true, silent = true })
vim.keymap.set({ 'n' }, '<leader>N',  ':e ~/.notes.md<cr>', { desc = 'Open notes', noremap = true, silent = true })

-- TODO: fix highlight groups and interaction on change theme background transparency
local statusline = require("statusline")
statusline.setup()
statusline.enable()

local cmbed = require("combed")
vim.keymap.set({ 'n' }, '<M-X>', cmbed.executeCommandInBuffer(false), { desc = 'Execute command in place', noremap = true, silent = true })
vim.keymap.set({ 'n' }, '<M-x>', cmbed.executeCommandInBuffer(true), { desc = 'Execute command in place and replace', noremap = true, silent = true })

local c_utils = require("c_utils")
vim.api.nvim_create_user_command('CHeaderThing', c_utils.generate_c_header_only_preprocs, { desc = 'Generate C header guard machinery' })
vim.api.nvim_create_user_command('PreprocessC', c_utils.preprocessCFile, { desc = 'Preprocess C File' })
vim.keymap.set({ 'n' }, '<leader>lh', c_utils.generate_c_header_only_preprocs, { desc = 'Generate C header guard machinery', noremap = true, silent = true })
vim.keymap.set({ 'n' }, '<leader>lp', c_utils.preprocessCFile, { desc = 'Preprocess C File', noremap = true, silent = true })

-- set UI component to transparent
-- local function set_transparent()
--   local groups = {
--     "Normal",
--     -- "NormalNC",
--     "EndOfBuffer",
--     "NormalFloat",
--     "FloatBorder",
--     "SignColumn",
--     "StatusLine",
--     "StatusLineNC",
--     "TabLine",
--     "TabLineFill",
--     "TabLineSel",
--     "ColorColumn",
--   }
--   for _, g in ipairs(groups) do
--     vim.api.nvim_set_hl(0, g, { bg = "none" })
--   end
--
--   vim.api.nvim_set_hl(0, "TabLineFill", { bg = "none", fg = "#767676" })
--   local accent = vim.utils.get_hl_info_by_name('IncSearch')
--   vim.api.nvim_set_hl(0, "TabLineSel", { bg = accent.fg, fg = "#000000" })
-- end

-- vim.keymap.set("n", "<C-ç>", function() vim.print(Statusline.get()) end, {})


local plugins = {
  require("plugins.plenary"),

  require("plugins.icons"),
  require("plugins.colorizer"),
  require("plugins.render-markdown"),
  require("plugins.todo-comments"),

  require("plugins.whichkey"),

  require("plugins.mini"),
  require("plugins.fzf"),
  require("plugins.undotree"),
  require("plugins.ufo"),
  require("plugins.aerial"),
  require("plugins.compile-mode"),
  require("plugins.gitsigns"),

  require("plugins.neogen"),

  require("plugins.alpha"),

  require("plugins.neogit"),

  require("plugins.hover"),
  require("plugins.fidget"),

  require("plugins.cmp"),
  require("plugins.dap"),
  require("plugins.treesitter"),
  require("plugins.lsp"),

  require("plugins.fyler"),

  require("plugins.pair"),

  require("plugins.languagetool"),
  require("plugins.ltex_extra"),

  -- Themes
  { src = vim.pack.gh("nyoom-engineering/oxocarbon.nvim") },
  { src = vim.pack.gh("artart222/nvim-enfocado") },
}

vim.pack.packit(plugins)


vim.keymap.hint("<leader>b", "Buffer")
vim.keymap.hint("<leader>L", "Source")
vim.keymap.hint("<leader>t", "Tab")

vim.keymap.hint("<leader>a", "Aerial")
vim.keymap.hint("<leader>c", "Compile")
vim.keymap.hint("<leader>f", "Find")
vim.keymap.hint("<leader>H", "GitSigns")
vim.keymap.hint("<leader>cn", "Next")
vim.keymap.hint("<leader>cp", "Previous")

vim.keymap.hint("<leader>g", "Goto")
vim.keymap.hint("<leader>w", "Workspace")

vim.keymap.hint("<leader>l", "LSP")
vim.keymap.hint("<leader>l/", "Twoslash Queries")
vim.keymap.hint("<leader>ls", "Split horizontaly and...")
vim.keymap.hint("<leader>lv", "Split verticaly and...")

vim.keymap.hint("<leader>d", "Debugger")


-- vim.keymap.set({'n', 'i'}, '<c-j>', function() vim.cmd("Inspect") end, {})

-- (
--    fenced_code_block
--    (info_string (language)) @lang
--    (code_fence_content) @injection.content
--    (#set! injection.language "glsl")
-- )

local dynamic_colors = require("dynamic_colors")
dynamic_colors.setup({
    path = "~/.cache/juiced.color",
    transparent = true,
})

vim.keymap.set("n", "<leader>.", function()
    local toggled, result = pcall(dynamic_colors.toggle_transparency)
    if not toggled then
        vim.notify(tostring(result), vim.log.levels.ERROR)
        return
    end
    vim.notify("Transparency " .. (result and "on" or "off"))
end, { desc = "Toggle dynamic_colors transparency" })


-- vim.keymap.set("n", "<leader>.", function()
--   if vim.g.transparent then
--     vim.cmd.colorscheme(vim.g.colors_name)
--     vim.g.transparent = false
--   else
--     set_transparent()
--     vim.g.transparent = true
--   end
-- end, { desc = "Toggle background transparency", silent = true, noremap = true })

vim.keymap.hint("<leader>lt", "Typst")
require("typst_preview").setup({
  debounce_ms = 200,
  start_mapping = "<leader>ltp",
  stop_mapping  = "<leader>ltP",
})

-- Colorscheme persistency
vim.utils.load_module("$HOME/.cache/nvim/colorscheme.lua", true)
-- set_transparent()

