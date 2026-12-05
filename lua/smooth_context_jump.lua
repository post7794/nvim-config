local M = {}

function M.jump()
    local neoscroll = require("neoscroll")
    local scroll = require("neoscroll.scroll")
    if scroll.scrolling then scroll:tear_down() end
    local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
    local tick = vim.api.nvim_buf_get_changedtick(buf)
    local before = vim.fn.winsaveview()

    -- Let Vim choose the destination and update the context mark/jumplist once.
    local count = vim.v.count > 0 and tostring(vim.v.count) or ""
    vim.cmd.normal({ bang = true, args = { count .. "''" } })
    if vim.api.nvim_get_current_win() ~= win or vim.api.nvim_get_current_buf() ~= buf then return end
    vim.fn.winline() -- Resolve the native destination's viewport before capturing it.
    local target = vim.fn.winsaveview()
    if before.topline == target.topline then return end

    local first, last = math.min(before.topline, target.topline), math.max(before.topline, target.topline)
    local height = vim.api.nvim_win_text_height(win, { start_row = first - 1, end_row = last - 2 }).all
    local distance = target.topline > before.topline and height or -height
    vim.fn.winrestview(before)
    local ok, err = pcall(function()
        neoscroll.scroll(distance, { move_cursor = true, duration = 250, winid = win })
        -- Keep subsequent keys queued until the jump is settled, as in Flash paging.
        vim.wait(1000, function() return not scroll.scrolling end, 10)
    end)
    if scroll.scrolling then scroll:tear_down() end
    if vim.api.nvim_get_current_win() == win and vim.api.nvim_get_current_buf() == buf
        and vim.api.nvim_buf_get_changedtick(buf) == tick then
        vim.fn.winrestview(target)
    end
    if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
end

return M
