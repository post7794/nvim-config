return {
    "saghen/blink.cmp",
    event = { "BufReadPre", "BufNewFile", "InsertEnter", "CmdlineEnter" },
    dependencies = {
        "rafamadriz/friendly-snippets",
    },

    version = "*",

    config = function()
        local blink = require("blink.cmp")
        local function lsp_first(a, b)
            local a_lsp = a.source_id == "lsp"
            local b_lsp = b.source_id == "lsp"
            if a_lsp ~= b_lsp then
                return a_lsp
            end
        end

        blink.setup({
            keymap = {
                preset = "super-tab",
                ["<Tab>"] = {
                    function()
                        if vim.bo.filetype == "rust" and vim.lsp.inline_completion then
                            return vim.lsp.inline_completion.get()
                        end
                    end,
                    function(cmp)
                        if cmp.snippet_active() then
                            return cmp.accept()
                        else
                            return cmp.select_and_accept()
                        end
                    end,
                    "snippet_forward",
                    function()
                        if vim.bo.filetype ~= "rust" and vim.lsp.inline_completion then
                            return vim.lsp.inline_completion.get()
                        end
                    end,
                    "fallback",
                },
            },
            appearance = { nerd_font_variant = "mono" },

            completion = {
                menu = { border = "rounded" },
                ghost_text = {
                    enabled = function()
                        return vim.bo.filetype ~= "rust" or not vim.lsp.inline_completion
                            or not vim.lsp.inline_completion.is_enabled({ bufnr = 0 })
                    end,
                },
                documentation = {
                    window = { border = "rounded" },
                    auto_show = true,
                    auto_show_delay_ms = 200,
                },
            },

            signature = { enabled = true },

            sources = {
                default = { "lsp", "path", "snippets", "buffer" },
                providers = {
                    lsp = {
                        name = "LSP",
                        module = "blink.cmp.sources.lsp",
                        fallbacks = {},
                        transform_items = function(_, items)
                            for _, item in ipairs(items) do
                                -- RA's qualified pattern snippets include the path in
                                -- filterText. Match their member name so Self::Variant
                                -- isn't penalized against an auto-import of Variant.
                                -- Keep label/textEdit/data intact for display and accept.
                                if item.client_name == "rust_analyzer"
                                    and item.preselect == true and item.insertTextFormat == 2
                                    and type(item.filterText) == "string"
                                then
                                    local member = item.filterText:match("::([%a_][%w_]*)$")
                                    local edit = item.textEdit and item.textEdit.newText or item.insertText
                                    if member and type(edit) == "string"
                                        and edit == item.filterText .. "$0"
                                    then
                                        item.filterText = member
                                        -- Blink caps usage-history bonuses at 6. Give
                                        -- RA's type-matched pattern a small preference
                                        -- so history cannot undo this equivalent match.
                                        if not item._rust_pattern_ranked then
                                            item.score_offset = (item.score_offset or 0) + 7
                                            item._rust_pattern_ranked = true
                                        end
                                    end
                                end
                                local detail = item.detail
                                if type(detail) == "string" and detail:find("%$%d") then
                                    local snippet_text = (item.textEdit and item.textEdit.newText) or item.insertText
                                    if snippet_text and detail == snippet_text then
                                        item.detail = nil
                                    else
                                        local cleaned = detail
                                            :gsub("%${%d+:([^}]*)}", "%1")
                                            :gsub("%${%d+}", "")
                                            :gsub("%$%d+", "")
                                        item.detail = cleaned ~= "" and cleaned or nil
                                    end
                                end
                            end
                            return items
                        end,
                    },
                },
            },

            fuzzy = {
                implementation = "prefer_rust_with_warning",
                sorts = function()
                    local line = vim.api.nvim_get_current_line()
                    local col = vim.api.nvim_win_get_cursor(0)[2]
                    local before = line:sub(1, col)
                    if not before:match("[%w_]$") then
                        return { lsp_first, "sort_text", "score", "exact" }
                    end
                    -- Rust semantic candidates outrank words copied from the buffer.
                    if vim.bo.filetype == "rust" then
                        return { lsp_first, "exact", "score", "sort_text", "label" }
                    end
                    return { "exact", "score", "sort_text" }
                end,
            },
        })

        vim.lsp.config("*", { capabilities = blink.get_lsp_capabilities() })
    end,

    opts_extend = { "sources.default" }
}
