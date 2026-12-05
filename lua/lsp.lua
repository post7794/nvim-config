vim.diagnostic.config({
    virtual_text = {
        prefix = "●",
        source = "if_many",
    },
    signs = true,
    underline = true,
    update_in_insert = false,
    severity_sort = true,
    float = {
        border = "rounded",
        source = "if_many",
        header = "",
        prefix = "",
    },
})

require("diagnostic_display").setup()

local group = vim.api.nvim_create_augroup("user-lsp-attach", { clear = true })
vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(event)
        local function map(lhs, rhs, desc)
            vim.keymap.set("n", lhs, rhs, { buffer = event.buf, silent = true, desc = desc })
        end

        map("K", vim.lsp.buf.hover, "Hover Documentation")
        map("gd", vim.lsp.buf.definition, "Go to Definition")
        map("gD", vim.lsp.buf.declaration, "Go to Declaration")
        map("gr", vim.lsp.buf.references, "Go to References")
        map("gi", vim.lsp.buf.implementation, "Go to Implementation")
        map("<leader>rn", vim.lsp.buf.rename, "Rename Symbol")
        map("<leader>ca", vim.lsp.buf.code_action, "Code Action")
        map("<leader>d", vim.diagnostic.open_float, "Line Diagnostics")
        map("[d", function() vim.diagnostic.jump({ count = -1 }) end, "Previous Diagnostic")
        map("]d", function() vim.diagnostic.jump({ count = 1 }) end, "Next Diagnostic")
    end,
})
