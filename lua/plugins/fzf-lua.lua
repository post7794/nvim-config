return {
    "ibhagwan/fzf-lua",
    cmd = "FzfLua",
    dependencies = {
        "nvim-tree/nvim-web-devicons",
    },
    keys = {
        {
            "<leader>ff",
            function()
                require("fzf-lua").files({ hidden = true, no_ignore = true })
            end,
            desc = "Find Files",
        },
        {
            "<leader>fg",
            function()
                require("fzf-lua").live_grep({ hidden = true })
            end,
            desc = "Live Grep",
        },
    },
    config = function()
        -- Patch: vim.nonnil missing in some Neovim builds
        if not vim.nonnil then
            vim.nonnil = function(val, ...)
                for i = 1, select("#", ...) do
                    local default = select(i, ...)
                    if val == nil then
                        val = default
                    end
                end
                return val
            end
        end

        require("fzf-lua").setup({
            files = {
                hidden = true,
                no_ignore = true,
            },
            grep = {
                hidden = true,
            },
        })
    end,
}
