return {
    "nvim-lualine/lualine.nvim",
    dependencies = {
        "nvim-tree/nvim-web-devicons"
    },

    config = function()
        require("lualine").setup({
            options = {
                theme = "auto",
                icons_enabled = true,
            },
            sections = {
                lualine_a = {
                    "mode",
                    {
                        function()
                            local register = vim.fn.reg_recording()
                            return register ~= "" and ("录宏 @" .. register .. " · 补全暂停") or ""
                        end,
                    },
                },
            },
        })

        -- Noice hides msg_showmode, including Vim's recording indicator.
        -- Refresh after RecordingLeave, when reg_recording() has been cleared.
        local group = vim.api.nvim_create_augroup("MacroRecordingStatus", { clear = true })
        vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
            group = group,
            callback = function()
                vim.schedule(function()
                    require("lualine").refresh({ place = { "statusline" }, force = true })
                end)
            end,
        })
    end
}
