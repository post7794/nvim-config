local M = {}

local function usable(buf, excluded)
    if not buf or buf <= 0 or (excluded and excluded[buf]) or not vim.api.nvim_buf_is_valid(buf)
        or not vim.bo[buf].buflisted or vim.bo[buf].buftype ~= "" then return false end
    local name = vim.api.nvim_buf_get_name(buf)
    return vim.bo[buf].modified or name == "" or vim.uv.fs_stat(name) ~= nil
end

local function replacement(win, excluded)
    local original = vim.w[win].oil_original_buffer
    if usable(original, excluded) then return original, vim.w[win].oil_original_view end
    local alternate = vim.api.nvim_win_call(win, function() return vim.fn.bufnr("#") end)
    if usable(alternate, excluded) then return alternate end
    local candidates = vim.fn.getbufinfo({ buflisted = 1 })
    table.sort(candidates, function(a, b) return a.lastused > b.lastused end)
    for _, info in ipairs(candidates) do
        if usable(info.bufnr, excluded) then return info.bufnr end
    end
    return vim.api.nvim_create_buf(true, false)
end

function M.close()
    local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
    if vim.bo[buf].modified then
        vim.notify("Oil 还有未保存的目录修改，请先保存或撤销。", vim.log.levels.WARN)
        return false
    end
    if vim.api.nvim_win_get_config(win).relative ~= "" then
        vim.api.nvim_win_close(win, false)
        return true
    end
    for _, other in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if other ~= win and vim.api.nvim_win_get_config(other).relative == "" then
            vim.api.nvim_win_close(win, false)
            return true
        end
    end
    -- Keep the last editing window; restore a useful buffer instead of :close.
    local target, view = replacement(win, { [buf] = true })
    vim.api.nvim_win_set_buf(win, target)
    if view then vim.api.nvim_win_call(win, function() vim.fn.winrestview(view) end) end
    return true
end

function M.select()
    local oil = require("oil")
    local entry = oil.get_cursor_entry()
    if not entry then return end
    if entry.type == "directory" then return oil.select() end
    local dir = oil.get_current_dir()
    if not dir then return oil.select() end
    local win = vim.api.nvim_get_current_win()
    local target = vim.fn.win_getid(vim.fn.winnr("l"))
    if target == win or vim.bo[vim.api.nvim_win_get_buf(target)].filetype == "oil" then
        return oil.select()
    end
    -- Preserve the sidebar workflow when a right-hand editor exists.
    vim.api.nvim_win_call(target, function() vim.cmd.edit(vim.fn.fnameescape(dir .. entry.name)) end)
end

local function deleted_paths(actions)
    local paths = {}
    for _, action in ipairs(actions or {}) do
        if action.type == "delete" and type(action.url) == "string" then
            local scheme, path = require("oil.util").parse_url(action.url)
            local adapter = require("oil.config").get_adapter_by_scheme(scheme)
            if path and adapter and adapter.name == "files" then
                path = vim.fs.normalize(require("oil.fs").posix_to_os_path(path)):gsub("/+$", "")
                paths[#paths + 1] = { path = path, directory = action.entry_type == "directory" }
            end
        end
    end
    return paths
end

function M.after_delete(actions)
    local paths, stale = deleted_paths(actions), {}
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.bo[buf].buftype == "" then
            local name = vim.fs.normalize(vim.api.nvim_buf_get_name(buf))
            for _, deleted in ipairs(paths) do
                if name == deleted.path or (deleted.directory and vim.startswith(name, deleted.path .. "/")) then
                    -- A failed/cancelled deletion or a recreated file must keep its buffer.
                    local stat, _, code = vim.uv.fs_stat(name)
                    if not stat and code == "ENOENT" then
                        if vim.bo[buf].modified then
                            if vim.b[buf].oil_deleted_path ~= name then
                                vim.b[buf].oil_deleted_path = name
                                vim.notify("文件已删除，已保留缓冲区中的未保存内容：" .. name, vim.log.levels.WARN)
                            end
                        else
                            stale[buf] = true
                        end
                    end
                    break
                end
            end
        end
    end
    for _, win in ipairs(vim.api.nvim_list_wins()) do
        if stale[vim.api.nvim_win_get_buf(win)] then
            local target = replacement(win, stale)
            vim.api.nvim_win_set_buf(win, target)
        end
    end
    local removed = {}
    for buf in pairs(stale) do
        if vim.api.nvim_buf_is_valid(buf) and not vim.bo[buf].modified then
            -- No force: a new edit or an autocmd must never be discarded.
            local ok, err = pcall(vim.api.nvim_buf_delete, buf, { force = false })
            if ok then removed[#removed + 1] = buf
            else vim.notify("无法清理已删除文件的缓冲区：" .. tostring(err), vim.log.levels.WARN) end
        end
    end
    return removed
end

function M.setup()
    local group = vim.api.nvim_create_augroup("OilWorkspaceLifecycle", { clear = true })
    vim.api.nvim_create_autocmd("User", {
        group = group, pattern = "OilActionsPost",
        callback = function(ev) M.after_delete(ev.data and ev.data.actions) end,
    })
end

return M
