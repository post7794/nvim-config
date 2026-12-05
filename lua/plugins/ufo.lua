return {
    {
        "kevinhwang91/promise-async",
        lazy = true,
    },
    {
        "kevinhwang91/nvim-ufo",
        event = { "BufReadPost", "BufNewFile" },
        dependencies = {
            "kevinhwang91/promise-async",
        },
        keys = {
            { "zC", function() require("ufo").closeAllFolds() end, desc = "Close All Folds" },
            { "zO", function() require("ufo").openAllFolds() end, desc = "Open All Folds" },
            {
                "zp",
                function()
                    local winid = require("ufo").peekFoldedLinesUnderCursor()
                    if not winid then
                        vim.lsp.buf.hover()
                    end
                end,
                desc = "Peek Fold",
            },
        },
        opts = {
            provider_selector = function(_, _, _)
                return { "treesitter", "indent" }
            end,
        },
    },
}
