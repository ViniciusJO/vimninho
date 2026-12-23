---@type PackitElement
return {
  { src = vim.pack.gh("nvim-mini/mini.pick") },
  {
    src = vim.pack.gh("moniquelive/rfc.nvim"),
    config = function()
      require("mini.pick").setup()
      require("rfc").setup({ picker = "mini" })
    end,
  }
}
