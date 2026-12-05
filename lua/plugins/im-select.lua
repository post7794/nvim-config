return {
    "keaising/im-select.nvim",
    event = "VeryLazy",
    config = function()
        if vim.fn.has("wsl") ~= 1 then
            require("im_select").setup()
            return
        end

        -- In WSL, /init expects both the path to the PE file and its argv[0].
        -- This also works when systemd has removed the Windows binfmt handler.
        local exe = vim.fn.exepath("nvim-ime.exe")
        local group = vim.api.nvim_create_augroup("im-select", { clear = true })
        if exe == "" then
            vim.notify("im-select: nvim-ime.exe was not found in PATH", vim.log.levels.WARN)
            return
        end

        local function build_args(action, mode)
            local args = { "/init", exe, "nvim-ime.exe", action }
            if mode then args[#args + 1] = mode end
            return args
        end

        local function handle_error(result)
            if result.code ~= 0 and result.code ~= 3 then
                vim.notify_once(
                    "im-select: WSL could not access the Windows IME (exit " .. result.code .. ")",
                    vim.log.levels.WARN
                )
            end
        end

        local function run_sync(action, mode)
            local result = vim.system(build_args(action, mode), { text = true, timeout = 900 }):wait()
            if result.code == 0 then return vim.trim(result.stdout or "") end
            handle_error(result)
        end

        local function run_async(action, mode)
            vim.system(build_args(action, mode), { text = true, timeout = 900 }, vim.schedule_wrap(handle_error))
        end

        local function prior_mode()
            local state = vim.g.im_select_saved_state
            if type(state) ~= "string" or not state:match("^%d+$") then return nil end
            if tonumber(state) <= 65535 then return state end
        end

        vim.api.nvim_create_autocmd("InsertLeave", {
            group = group,
            callback = function()
                local mode = run_sync("leave")
                if mode and mode:match("^%d+$") then vim.g.im_select_saved_state = mode end
            end,
        })
        vim.api.nvim_create_autocmd("InsertEnter", {
            group = group,
            callback = function()
                local mode = prior_mode()
                if mode then run_async("restore", mode) end
            end,
        })
        vim.api.nvim_create_autocmd("CmdlineLeave", {
            group = group,
            callback = function() run_async("normal") end,
        })
    end,
}
