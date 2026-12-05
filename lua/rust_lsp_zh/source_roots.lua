local M = {}
local options = {}
local states, buffers = {}, {}

local function live(client)
  return vim.lsp.get_client_by_id(client.id) == client and not client:is_stopped()
end

local function canonical(path)
  return type(path) == "string" and vim.uv.fs_realpath(path) or nil
end

local function original_message(diagnostic)
  local raw = diagnostic.user_data and diagnostic.user_data.lsp
  local saved = raw and type(raw.data) == "table" and raw.data["rust-lsp-zh/original-messages/v1"]
  return type(saved) == "table" and saved.message or (raw and raw.message) or diagnostic.message or ""
end

local function owned(client, diagnostic)
  if diagnostic.code ~= "E0583" and diagnostic.code ~= "unresolved-module" then return false end
  local namespace = diagnostic.namespace and vim.diagnostic.get_namespace(diagnostic.namespace)
  local name = namespace and namespace.name or ""
  local base = "nvim.lsp." .. client.name .. "." .. client.id
  if name ~= base and name:sub(1, #base + 1) ~= base .. "." then return false end
  return original_message(diagnostic):find("unresolved module, can't find module file:", 1, true) ~= nil
end

local function state_for(client)
  if not states[client.id] then
    states[client.id] = { root = client.root_dir, pending = {}, attempted = {}, additions = {}, updates = 0, restarts = 0 }
  end
  return states[client.id]
end

local function module_text(buf)
  local full = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "rust")
  if not ok or not parser then return full end
  local parsed, trees = pcall(parser.parse, parser)
  if not parsed or not trees or not trees[1] then return full end

  -- A broken function must not prevent discovery of complete module declarations.
  -- Tree-sitter isolates top-level items; syn still validates/decodes their attributes.
  -- Keep every attached attribute (including cfg_attr) and original line positions.
  local chunks, row, col = {}, 0, 0
  local first, invalid = nil, false
  for node in trees[1]:root():iter_children() do
    local kind = node:type()
    if kind == "attribute_item" then
      first = first or node
      invalid = invalid or node:has_error()
    elseif kind ~= "line_comment" and kind ~= "block_comment" then
      if kind == "mod_item" and not invalid and not node:has_error() then
        local sr, sc = (first or node):range()
        local _, _, er, ec = node:range()
        if sr > row then
          chunks[#chunks + 1] = string.rep("\n", sr - row)
          col = 0
        end
        chunks[#chunks + 1] = string.rep(" ", sc - col)
        chunks[#chunks + 1] = table.concat(vim.api.nvim_buf_get_text(buf, sr, sc, er, ec, {}), "\n")
        row, col = er, ec
      end
      first, invalid = nil, false
    end
  end
  return table.concat(chunks)
end

local function restart(client, state, settings, added)
  local config = vim.deepcopy(client.config)
  config.workspace_folders = vim.deepcopy(client.workspace_folders)
  config.settings = settings
  config.init_options = vim.tbl_deep_extend("force", config.init_options or {}, settings["rust-analyzer"])
  local attached = {}
  for buf in pairs(client.attached_buffers) do attached[#attached + 1] = buf end
  table.sort(attached)
  state.restarting = true
  local attempts = 0
  local function resume()
    -- Wait for this client's exit only. Other LSP clients keep their sessions.
    if vim.lsp.get_client_by_id(client.id) then
      attempts = attempts + 1
      if attempts < 200 then vim.defer_fn(resume, 50); return end
      state.error = "Rust 源码目录已识别，但旧 RA 客户端未能退出"
      state.restarting = false
      vim.notify(state.error, vim.log.levels.WARN)
      return
    end
    local valid = vim.tbl_filter(function(buf)
      return vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "rust"
    end, attached)
    if #valid == 0 then state.restarting = false; return end
    local ok, id = pcall(vim.lsp.start, config, {
      bufnr = valid[1],
      reuse_client = function(candidate)
        return candidate.name == client.name and candidate.root_dir == state.root
          and vim.deep_equal(candidate.config.settings, settings)
      end,
    })
    if not ok or not id then
      state.error = "RA 客户端重启失败：" .. tostring(id)
      state.restarting = false
      vim.notify(state.error, vim.log.levels.ERROR)
      return
    end
    states[id], states[client.id] = state, nil
    state.restarting = false
    state.restarts = state.restarts + 1
    state.updates = state.updates + 1
    vim.list_extend(state.additions, added)
    for i = 2, #valid do vim.lsp.buf_attach_client(valid[i], id) end
  end
  client:stop()
  vim.defer_fn(resume, 50)
end

local function submit(client, state)
  state.scheduled = false
  if not live(client) or state.restarting or client.root_dir ~= state.root then return end
  local settings = vim.deepcopy(client.settings or client.config.settings or {})
  settings["rust-analyzer"] = settings["rust-analyzer"] or {}
  local ra = settings["rust-analyzer"]
  ra.vfs = ra.vfs or {}
  local includes = vim.deepcopy(ra.vfs.extraIncludes or {})
  local present = {}
  for _, path in ipairs(includes) do present[canonical(path) or path] = true end
  local added = {}
  for path in pairs(state.pending) do
    if not present[path] then
      includes[#includes + 1] = path
      added[#added + 1] = path
    end
  end
  state.pending = {}
  if #added == 0 then return end
  ra.vfs.extraIncludes = includes
  -- RA may retain source roots when Cargo metadata is unchanged, even after
  -- reloadWorkspace. Start this client with the new includes and resend buffers.
  restart(client, state, settings, added)
end

local function apply(client, buf, modules)
  if not live(client) or not vim.api.nvim_buf_is_valid(buf) then return end
  local origin = canonical(vim.api.nvim_buf_get_name(buf))
  if not origin then return end
  local state = state_for(client)
  if state.restarting then return end
  for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
    if owned(client, diagnostic) then
      for _, module in ipairs(modules) do
        if type(module.line) == "number" and module.line >= diagnostic.lnum
          and module.line <= (diagnostic.end_lnum or diagnostic.lnum) then
          local target = canonical(module.path)
          local stat = target and vim.uv.fs_stat(target)
          if target and target ~= origin and target:sub(-3) == ".rs" and stat and stat.type == "file"
            and not state.attempted[target] then
            -- Only directories of actual source references are added, never a guessed workspace parent.
            state.attempted[target] = true
            state.pending[vim.fs.dirname(origin)] = true
            state.pending[vim.fs.dirname(target)] = true
          end
        end
      end
    end
  end
  if next(state.pending) and not state.scheduled then
    state.scheduled = true
    vim.defer_fn(function() submit(client, state) end, 200)
  end
end

function M.attach(client, buf)
  if not client or client.name ~= "rust_analyzer" or not live(client)
    or not vim.api.nvim_buf_is_loaded(buf) then return end
  local needed = false
  for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
    if owned(client, diagnostic) then needed = true; break end
  end
  if not needed then return end
  local path = vim.api.nvim_buf_get_name(buf)
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local cached = buffers[buf]
  if cached and cached.tick == tick and cached.path == path then
    if cached.modules then apply(client, buf, cached.modules) end
    return
  end
  local helper = options.helper or vim.fn.expand("~/.local/bin/rust-pilot-lsp")
  if vim.fn.executable(helper) ~= 1 then return end
  cached = { tick = tick, path = path }
  buffers[buf] = cached
  local text = module_text(buf)
  -- Incomplete module declarations stay untouched, even when other items parse.
  vim.system({ helper, "--module-paths-json" }, {
    text = true, stdin = vim.json.encode({ path = path, text = text }), timeout = 5000,
  }, vim.schedule_wrap(function(result)
    if buffers[buf] ~= cached or not vim.api.nvim_buf_is_loaded(buf)
      or vim.api.nvim_buf_get_changedtick(buf) ~= tick then return end
    local ok, value = pcall(vim.json.decode, result.stdout or "")
    if result.code ~= 0 or not ok or type(value) ~= "table" or type(value.modules) ~= "table" then
      cached.modules = {}
      cached.error = "module path helper failed"
      return
    end
    cached.modules = value.modules
    cached.error = value.parse_error
    for _, current in ipairs(vim.lsp.get_clients({ name = "rust_analyzer", bufnr = buf })) do
      apply(current, buf, cached.modules)
    end
  end))
end

function M.status()
  local result = {}
  for _, client in ipairs(vim.lsp.get_clients({ name = "rust_analyzer" })) do
    local state = states[client.id]
    local parse_errors = {}
    for buf in pairs(client.attached_buffers) do
      local cached = buffers[buf]
      if cached and cached.error then
        parse_errors[#parse_errors + 1] = { path = cached.path, error = cached.error }
      end
    end
    result[#result + 1] = {
      root = client.root_dir, updates = state and state.updates or 0,
      restarts = state and state.restarts or 0, error = state and state.error or nil,
      added_directories = state and vim.deepcopy(state.additions) or {},
      parse_errors = parse_errors,
    }
  end
  return result
end

function M.setup(opts)
  options = opts or options
  local group = vim.api.nvim_create_augroup("RustLspSourceRoots", { clear = true })
  local function check(buf)
    for _, client in ipairs(vim.lsp.get_clients({ name = "rust_analyzer", bufnr = buf })) do M.attach(client, buf) end
  end
  vim.api.nvim_create_autocmd({ "DiagnosticChanged", "BufWritePost", "BufEnter", "TextChanged", "InsertLeave" }, {
    group = group, callback = function(ev) check(ev.buf) end,
  })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group, callback = function(ev) M.attach(vim.lsp.get_client_by_id(ev.data.client_id), ev.buf) end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group, callback = function(ev) buffers[ev.buf] = nil end,
  })
  vim.api.nvim_create_user_command("RustLspPathInfo", function() vim.print(M.status()) end,
    { force = true, desc = "查看 Rust 跨目录源码兼容配置" })
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do check(buf) end
end

return M
