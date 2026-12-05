return {
    "akinsho/toggleterm.nvim",
    cmd = "ToggleTerm",
    keys = {
        { "<leader>`", "<Cmd>ToggleTerm size=10 direction=horizontal<CR>", desc = "Open Bottom Terminal" },
    },
    opts = {
        start_in_insert = false,
    },
}
