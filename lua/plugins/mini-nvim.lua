return {
    "nvim-mini/mini.nvim",
    event = { "BufReadPost", "BufNewFile" },

    config = function()
        -- Auto pairs
        require("mini.pairs").setup({})

        -- Surround
        require("mini.surround").setup({
            mappings = {
                add = "ys",
                delete = "ds",
                replace = "cs",
                find = "ysf",
                find_left = "ysF",
                highlight = "",
                update_n_lines = "",
                suffix_last = "",
                suffix_next = "",
            },
        })

        -- Visual S surrounds the selection; Flash uses lowercase s.
        vim.keymap.set("x", "S", [[:<C-u>lua MiniSurround.add('visual')<CR>]],
            { silent = true, desc = "Surround selection" })

        -- Move lines/selection (normal & visual: Alt+hjkl)
        require("mini.move").setup({})

        -- Indent scope highlight (no animation)
        require("mini.indentscope").setup({
            draw = {
                animation = function() return 0 end,
            },
            symbol = "▎",
        })
    end,
}
