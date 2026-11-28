return {
  src = vim.pack.gh("liba2k/languagetool.nvim"),
  config = function()
    require("languagetool").setup({
      -- TODO: use public URL
      server_url = "http://192.168.100.11:8081",
      language = "auto",
    });

    vim.keymap.hint("<leader>s", "Speel and grammar checker");
    vim.keymap.set({"n"}, "<leader>sc", "<cmd>LTCheck<cr>", { desc = "Check line" });
    vim.keymap.set({"v"}, "<leader>sc", ":LTCheck<cr>", { desc = "Check selection" });
    vim.keymap.set({"n"}, "<leader>sb", "<cmd>LTCheckBuffer<cr>", { desc = "Check buffer" });
    vim.keymap.set({"n"}, "<leader>sf", "<cmd>LTFix<cr>", { desc = "Show fixes" });
    vim.keymap.set({"n"}, "<leader>sx", "<cmd>LTClear<cr>", { desc = "Clear diagnostics" });
  end
}

-- {
--   opts = {
--     server_url = "http://localhost:8081",
--     language = "en-US",
--   },
--   keys = {
--     { "<leader>lc", "<cmd>LTCheck<cr>", desc = "Check line" },
--     { "<leader>lc", ":LTCheck<cr>", mode = "v", desc = "Check selection" },
--     { "<leader>lb", "<cmd>LTCheckBuffer<cr>", desc = "Check buffer" },
--     { "<leader>lf", "<cmd>LTFix<cr>", desc = "Show fixes" },
--     { "<leader>lx", "<cmd>LTClear<cr>", desc = "Clear diagnostics" },
--   },
-- }
