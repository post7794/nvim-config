return {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    event = { "BufReadPre", "BufNewFile" },
    cmd = { "TSInstall", "TSUpdate", "TSLog" },
    build = ":TSUpdate",

    config = function()
        local ts = require("nvim-treesitter")
        ts.setup({})

        local group = vim.api.nvim_create_augroup("user-treesitter-start", { clear = true })
        vim.api.nvim_create_autocmd("FileType", {
            group = group,
            pattern = { "rust", "toml", "markdown", "lua" },
            callback = function(event)
                pcall(vim.treesitter.start, event.buf)
            end,
        })
    end,
}
