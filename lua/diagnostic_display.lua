local M = {}

local function configure_client(client)
  for _, is_pull in ipairs({ false, true }) do
    local ok, ns = pcall(vim.lsp.diagnostic.get_namespace, client.id, is_pull)
    if ok and ns then vim.diagnostic.config({ update_in_insert = false }, ns) end
  end
end

function M.setup()
  vim.diagnostic.config({ update_in_insert = false })
  for _, client in ipairs(vim.lsp.get_clients()) do configure_client(client) end

  local group = vim.api.nvim_create_augroup("DiagnosticDisplayOutsideInsert", { clear = true })
  vim.api.nvim_create_autocmd("InsertEnter", {
    group = group,
    callback = function(ev) vim.diagnostic.hide(nil, ev.buf) end,
  })
  vim.api.nvim_create_autocmd("InsertLeave", {
    group = group,
    callback = function(ev)
      -- The mode transition completes after InsertLeave callbacks finish.
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(ev.buf) or not vim.api.nvim_buf_is_loaded(ev.buf) then return end
        if vim.api.nvim_get_current_buf() == ev.buf and vim.api.nvim_get_mode().mode:sub(1, 1) == "i" then return end
        vim.diagnostic.show(nil, ev.buf)
      end)
    end,
  })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(ev)
      -- Apply after on_attach, including callbacks retained by an existing client.
      vim.schedule(function()
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if client then configure_client(client) end
      end)
    end,
  })
  if vim.api.nvim_get_mode().mode:sub(1, 1) == "i" then
    vim.diagnostic.hide(nil, vim.api.nvim_get_current_buf())
  end
end

return M
