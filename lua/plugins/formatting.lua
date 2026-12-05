return {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
        {
            "<leader>gf",
            function()
                require("conform").format({ async = true, lsp_format = "fallback" })
            end,
            mode = { "n", "v" },
            desc = "Format Code",
        },
    },
    opts = {
        formatters_by_ft = {
            rust = { "rustfmt" },
        },
        format_on_save = function(bufnr)
            if vim.bo[bufnr].filetype ~= "rust" then
                return
            end
            return { timeout_ms = 500, lsp_format = "fallback" }
        end,
    },
}
