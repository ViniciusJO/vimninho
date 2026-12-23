---@type PackitElement
return {
  src = vim.pack.gh('neet-007/rfc-view.nvim'),
  version = 'master',
  -- run = 'cd go && go build main.go',
  data = {
    build = 'cd go && go build main.go'
  },
  config = function()
    require('rfcview').setup {
      delete_buffers_when_closing = true,
      -- keys = {
      --   -- Global keymaps to open and close the plugin's main interface
      --   {
      --     '<leader>ro',
      --     function()
      --       require('rfcview').open_rfc()
      --     end,
      --     desc = '[R]FC [O]pen Main Window',
      --   },
      --   {
      --     '<leader>rc',
      --     function()
      --       require('rfcview').close_rfc()
      --     end,
      --     desc = '[R]FC [C]lose All Windows',
      --   },
      -- },
    }

    local status_ok, rfcview = pcall(require, "rfcview")
    if not status_ok then
      print("Error: Could not require 'rfcview'.")
    end

    vim.keymap.hint("<leader>r", "RFC View")

    vim.keymap.set("n", "<leader>ro", function()
      if status_ok and type(rfcview.open_rfc) == "function" then
        rfcview.open_rfc()
      end
    end, { desc = "Open RFC plugin" })

    vim.keymap.set("n", "<leader>rc", function()
      if status_ok and type(rfcview.close_rfc) == "function" then
        rfcview.close_rfc()
      end
    end, { desc = "Close RFC plugin" })
  end,
}

-- Remember to define your global keymaps separately if using Packer:
-- Example:
--[[
local status_ok, rfcview = pcall(require, "rfcview")
if not status_ok then
	print("Error: Could not require 'rfcview'.")
end

vim.keymap.set("n", "<leader>ro", function()
	if status_ok and type(rfcview.open_rfc) == "function" then
		rfcview.open_rfc()
	end
end, { desc = "Open RFC plugin" })

vim.keymap.set("n", "<leader>rc", function()
	if status_ok and type(rfcview.close_rfc) == "function" then
		rfcview.close_rfc()
	end
end, { desc = "Close RFC plugin" })
--]]
