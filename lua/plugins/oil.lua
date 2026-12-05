return {
    "stevearc/oil.nvim",
    dependencies = {
        "nvim-tree/nvim-web-devicons",
    },

    config = function()
        require("oil_workspace").setup()
        require("oil").setup({
            default_file_explorer = true,
            -- Refresh when programs create/delete files outside Oil.
            -- Oil pauses automatic refresh while directory edits are unsaved.
            watch_for_changes = true,
            columns = {
                "icon",
            },
            view_options = {
                show_hidden = true,
            },
            keymaps = {
                ["<C-s>"] = { "actions.select", opts = { vertical = true } },
                ["q"] = function() require("oil_workspace").close() end,
                ["<CR>"] = function() require("oil_workspace").select() end,
            },
        })

        vim.keymap.set("n", "<leader>e", function()
            for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
                if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "oil" then
                    if vim.api.nvim_get_current_win() == win then
                        vim.cmd.wincmd("p")
                    else
                        vim.fn.win_gotoid(win)
                    end
                    return
                end
            end
            vim.cmd("leftabove vsplit")
            vim.cmd("vertical resize 25")
            require("oil").open()
        end, { desc = "Open Oil File Manager", silent = true })
    end,
}
