return {
    "karb94/neoscroll.nvim",
    opts = {
        mappings = {},
        easing = "quadratic",
    },
    keys = {
        {
            "''",
            function() require("smooth_context_jump").jump() end,
            mode = "n",
            desc = "Jump to previous context smoothly",
            silent = true,
        },
        {
            "<PageDown>",
            function() require("neoscroll").ctrl_f({ duration = 250 }) end,
            mode = { "n", "x", "i" },
            desc = "Scroll down smoothly",
            silent = true,
        },
        {
            "<PageUp>",
            function() require("neoscroll").ctrl_b({ duration = 250 }) end,
            mode = { "n", "x", "i" },
            desc = "Scroll up smoothly",
            silent = true,
        },
    },
}
