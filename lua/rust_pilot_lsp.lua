local M = {}

local STATE_FILE = vim.fn.expand("~/.local/state/rust-pilot/lsp-backend")

local function read_backend()
  local ok, lines = pcall(vim.fn.readfile, STATE_FILE)
  if ok and type(lines) == "table" and lines[1] then
    local val = vim.trim(lines[1])
    if val == "ridx" or val == "ra" then return val end
  end
  return "ra"
end

local function write_backend(name)
  vim.fn.mkdir(vim.fn.fnamemodify(STATE_FILE, ":h"), "p")
  vim.fn.writefile({ name }, STATE_FILE)
end

local function manifest(buf)
  return vim.fs.find("Cargo.toml", { path = vim.fs.dirname(vim.api.nvim_buf_get_name(buf)), upward = true })[1]
end

local function toggle_inline()
  require("rust_pilot_inline").toggle()
end

local function configure_diagnostics(client_id)
  for _, is_pull in ipairs({ false, true }) do
    local ok, ns = pcall(vim.lsp.diagnostic.get_namespace, client_id, is_pull)
    if ok and ns then
      vim.diagnostic.config({ update_in_insert = false }, ns)
    end
  end
end

local function attach_semantic(client, buf)
  configure_diagnostics(client.id)
  local function map(key, action, desc)
    vim.keymap.set("n", key, action, { buffer = buf, silent = true, desc = desc })
  end
  -- Tab accepts Qwen when both suggestions are visible. Ctrl-Y chooses the menu item.
  vim.keymap.set("i", "<C-y>", function()
    local cmp = package.loaded["blink.cmp"]
    if cmp and cmp.is_menu_visible() and cmp.select_and_accept() then return "" end
    return "<C-y>"
  end, { buffer = buf, silent = true, expr = true, desc = "Rust Accept Completion Menu" })
  map("<leader>ri", toggle_inline, "Qwen Toggle Inline Completion (Persistent)")
  map("<leader>rh", vim.lsp.buf.hover, "Rust Hover")
  map("<leader>ro", function()
    local path = manifest(buf)
    if path then vim.cmd.edit(vim.fn.fnameescape(path)) end
  end, "Rust Open Cargo.toml")
end

local function attach_qwen(client, buf)
  configure_diagnostics(client.id)
  require("rust_pilot_inline").attach(client, buf)
end

local function map_runnables(buf)
  vim.keymap.set("n", "<leader>rr", function() require("rust_pilot_runs").select(buf) end,
    { buffer = buf, silent = true, desc = "Rust Runnables" })
end

local function stop_client_name(name)
  vim.lsp.enable(name, false)
  for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
    client:stop(true)
  end
end

function M.apply_backend(backend, persist)
  if backend ~= "ridx" and backend ~= "ra" then
    vim.notify("未知后端: " .. tostring(backend) .. "（可选: ridx / ra）", vim.log.levels.ERROR)
    return
  end
  if persist then write_backend(backend) end
  M.current_backend = backend

  local root_cache = {}
  local function workspace_root(buf, on_dir)
    local path = vim.api.nvim_buf_get_name(buf)
    local dir = vim.fs.dirname(path) or vim.fn.getcwd()
    local marker = vim.fs.find({ "Cargo.toml", "rust-project.json" }, { path = dir, upward = true, type = "file" })[1]
    if not marker then return on_dir(vim.fs.root(buf, ".git") or dir) end
    if vim.fs.basename(marker) ~= "Cargo.toml" then return on_dir(vim.fs.dirname(marker)) end
    if root_cache[marker] then return on_dir(root_cache[marker]) end
    -- locate-project reads the manifests without building dependencies or starting an index.
    vim.system({ "cargo", "locate-project", "--workspace", "--message-format", "plain", "--manifest-path", marker },
      { cwd = vim.fs.dirname(marker), text = true }, vim.schedule_wrap(function(result)
        local manifest_path = result.code == 0 and vim.trim(result.stdout or "") or ""
        local root = manifest_path ~= "" and vim.fs.dirname(manifest_path) or vim.fs.dirname(marker)
        if manifest_path ~= "" then root_cache[marker] = root end
        if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_is_loaded(buf) then on_dir(root) end
      end))
  end

  local zh = vim.fn.expand("~/.local/bin/rust-lsp-zh")
  local pilot = vim.fn.expand("~/.local/bin/rust-pilot-lsp")
  local zh_env = { RUST_LSP_ZH_MISSING_LOG = vim.fn.stdpath("state") .. "/rust-lsp-zh/untranslated.jsonl" }

  if backend == "ridx" then
    stop_client_name("rust_analyzer")
    stop_client_name("qwen_inline")
    vim.lsp.config("ridx", {
      cmd = { zh, "--server", vim.fn.expand("~/.local/bin/ridx"), "--style", "chinese" },
      cmd_env = zh_env,
      filetypes = { "rust" },
      root_dir = workspace_root,
      -- Use push publishDiagnostics for unsaved session-compile results; display follows editor mode.
      capabilities = {
        textDocument = {
          diagnostic = vim.NIL,
        },
      },
      on_init = function(client)
        -- ridx semanticTokens/full/delta diffs u32 elements without 5-element token alignment,
        -- which can produce truncated tuples (nil modifiers) in Neovim; full tokens take <1ms.
        local st = client.server_capabilities.semanticTokensProvider
        if type(st) == "table" and type(st.full) == "table" then
          st.full = true
        end
      end,
      on_attach = attach_semantic,
    })
    -- ridx already handles unsaved compiler diagnostics natively; Qwen runs inline-only.
    vim.lsp.config("qwen_inline", {
      cmd = { pilot, "--inline-only", "--model", "qwen" },
      filetypes = { "rust" },
      root_dir = workspace_root,
      on_attach = attach_qwen,
    })
    vim.lsp.enable({ "ridx", "qwen_inline" })
  else
    require("rust_lsp_zh.source_roots").setup()
    stop_client_name("ridx")
    stop_client_name("qwen_inline")
    local settings = {
      numThreads = 2,
      cachePriming = { enable = false },
      checkOnSave = false,
      check = { command = "check" },
      -- Keep the cursor in the call; choose a real local argument from completion.
      completion = { callable = { snippets = "add_parentheses" } },
    }
    vim.lsp.config("rust_analyzer", {
      cmd = { zh, "--server", "/usr/local/bin/rust-analyzer", "--style", "chinese" },
      cmd_env = zh_env,
      filetypes = { "rust" },
      root_dir = workspace_root,
      settings = { ["rust-analyzer"] = settings },
      init_options = settings,
      on_attach = attach_semantic,
    })
    vim.lsp.config("qwen_inline", {
      cmd = { zh, "--server", pilot, "--style", "chinese", "--", "--companion", "--config", vim.fn.expand("~/.config/rust-pilot/companion.json"), "--model", "qwen" },
      cmd_env = zh_env,
      filetypes = { "rust" },
      root_dir = workspace_root,
      on_attach = attach_qwen,
    })
    vim.lsp.enable({ "rust_analyzer", "qwen_inline" })
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("RustPilotRunnables", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group, pattern = "rust", callback = function(ev) map_runnables(ev.buf) end,
  })
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "rust" then map_runnables(buf) end
  end
  vim.api.nvim_create_user_command("RustPilotToggle", toggle_inline, { force = true, desc = "开关全部 Rust 文件的 Qwen 内联补全并保存偏好" })
  vim.api.nvim_create_user_command("RustLspBackend", function(opts)
    local arg = vim.trim(opts.args or "")
    if arg == "" then
      vim.notify("当前 Rust LSP 后端: " .. tostring(M.current_backend or read_backend()) .. "（用法: :RustLspBackend ridx 或 :RustLspBackend ra）")
      return
    end
    M.apply_backend(arg, true)
    vim.notify("Rust LSP 已切换到: " .. arg)
  end, {
    force = true,
    nargs = "?",
    complete = function() return { "ridx", "ra" } end,
    desc = "切换 Rust LSP 后端 (ridx / ra)",
  })

  M.apply_backend(read_backend(), false)
end

return M
