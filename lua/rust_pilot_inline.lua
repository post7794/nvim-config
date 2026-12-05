local M = {}
local api = vim.api
local method = "textDocument/inlineCompletion"
local state_file = vim.fn.stdpath("state") .. "/rust-pilot/inline-enabled"
local ok, lines = pcall(vim.fn.readfile, state_file)
local enabled = ok and lines[1] == "on" or false
local generation = 0

local function allowed(buf)
  return enabled and api.nvim_buf_is_valid(buf)
    and vim.lsp.inline_completion.is_enabled({ bufnr = buf })
end

local function apply(buf)
  vim.b[buf].rust_pilot_inline = enabled
  if not enabled then
    for _, client in ipairs(vim.lsp.get_clients({ name = "qwen_inline", bufnr = buf })) do
      for id, request in pairs(client.requests or {}) do
        if request.method == method and request.bufnr == buf and request.type == "pending" then
          client:cancel_request(id)
        end
      end
    end
  end
  vim.lsp.inline_completion.enable(enabled, { bufnr = buf })
end

function M.attach(client, buf)
  if not vim.lsp.inline_completion then return end
  if not client._rust_pilot_inline_guard then
    client._rust_pilot_inline_guard = true
    local request = client.request
    client.request = function(self, name, params, handler, target)
      if name ~= method then return request(self, name, params, handler, target) end
      local buffer = target and target ~= 0 and target or api.nvim_get_current_buf()
      if not allowed(buffer) then return false end
      local epoch = generation
      -- A response already in flight must not resurrect a disabled preview,
      -- even if the user has since toggled completion off and back on.
      if handler then
        local original = handler
        handler = function(...)
          if epoch == generation and allowed(buffer) then return original(...) end
        end
      end
      return request(self, name, params, handler, target)
    end
  end
  apply(buf)
end

function M.set_enabled(value)
  vim.fn.mkdir(vim.fn.fnamemodify(state_file, ":h"), "p")
  assert(vim.fn.writefile({ value and "on" or "off" }, state_file) == 0,
    "Could not save Qwen inline completion preference")
  enabled = value
  generation = generation + 1
  if vim.lsp.inline_completion then
    for _, buf in ipairs(api.nvim_list_bufs()) do
      if api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "rust" then apply(buf) end
    end
  end
end

function M.toggle()
  if vim.bo.filetype ~= "rust" or not vim.lsp.inline_completion then return end
  M.set_enabled(not enabled)
  vim.notify(enabled and "Qwen 内联补全已开启（所有 Rust 文件，重启后保留）"
    or "Qwen 内联补全已关闭（所有 Rust 文件，重启后保留）")
end

function M.is_enabled() return enabled end

return M
