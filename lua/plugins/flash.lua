local function page(method)
    return function(state)
        local scroll = require("neoscroll.scroll")
        require("neoscroll")[method]({ duration = 250, winid = state.win })
        -- Animate while Flash owns the input loop. Finish before reading the
        -- next label or Esc, so a pending timer cannot move the cursor later.
        local finished = vim.wait(1000, function()
            state.pos = require("flash.search.pos")(state.win)
            state:update()
            vim.cmd.redraw()
            return not scroll.scrolling
        end, 10)
        if not finished and scroll.scrolling then
            scroll:tear_down()
        end
        state.pos = require("flash.search.pos")(state.win)
        state:update({ force = true })
        -- Keep searching even when the new page has no matches.
        return true
    end
end

local page_actions = {
    ["<PageDown>"] = page("ctrl_f"),
    ["<PageUp>"] = page("ctrl_b"),
}

return {
    "folke/flash.nvim",
    dependencies = { "karb94/neoscroll.nvim" },

    opts = {
        search = {
            multi_window = false,
        },
        modes = {
            char = { enabled = false },
        },
    },

    keys = {
        { "s", mode = { "n", "x", "o" }, function() require("flash").jump({ actions = page_actions }) end, desc = "Flash", nowait = true },
    },
}
