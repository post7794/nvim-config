-- Cargo supplies targets; libtest supplies the exact names of individual tests.
local M = {}
local latest_terminal
local generation = 0
local api = vim.api
local function append(list, ...)
  return vim.list_extend(vim.list_extend({}, list), { ... })
end

local function notify(text)
  vim.notify(text, vim.log.levels.WARN, { title = 'Runnables' })
end

local function terminal(args, cwd)
  if latest_terminal and api.nvim_buf_is_valid(latest_terminal) then
    api.nvim_buf_delete(latest_terminal, { force = true })
  end
  local buf = api.nvim_create_buf(false, true)
  latest_terminal = buf
  vim.cmd.split()
  api.nvim_win_set_buf(0, buf)
  vim.cmd('resize -5')
  vim.keymap.set('n', '<Esc>', '<Cmd>q<CR>', { buffer = buf, silent = true })
  local job = vim.fn.jobstart(args, { term = true, cwd = cwd })
  if job <= 0 then notify('无法启动 ' .. table.concat(args, ' ')) end
end

local function choose(items, done)
  vim.ui.select(items, {
    prompt = 'Runnables', kind = 'rust-tools/runnables',
    format_item = function(item) return item.label end,
  }, function(item) if item then done(item) end end)
end

local function cargo(args, ctx, done)
  vim.system(args, { text = true, cwd = ctx.cwd }, vim.schedule_wrap(function(result)
    if ctx.id ~= generation or not api.nvim_buf_is_valid(ctx.buf) or api.nvim_get_current_buf() ~= ctx.buf then return end
    if result.code ~= 0 then
      return notify(vim.trim(result.stderr or '') ~= '' and vim.trim(result.stderr) or ('Cargo 退出码 ' .. result.code))
    end
    done(result.stdout or '')
  end))
end

local function test_names(ctx, target, cursor_name)
  cargo(append(target, '--', '--list', '--format', 'terse'), ctx, function(stdout)
    local tests = {}
    for line in stdout:gmatch('[^\r\n]+') do
      local name = line:match('^(.-): test$')
      if name and (not cursor_name or (name:match('([^:]+)$') == cursor_name)) then
        table.insert(tests, { label = 'test ' .. name, name = name })
      end
    end
    if #tests == 0 then
      return notify(cursor_name and ('此目标中没有用例 ' .. cursor_name) or '此目标没有列出可运行的测试')
    end
    local function run(item)
      terminal(append(target, '--', item.name, '--exact', '--include-ignored', '--nocapture'), ctx.cwd)
    end
    if cursor_name and #tests == 1 then run(tests[1]) else choose(tests, run) end
  end)
end

-- Only offer a cursor shortcut inside an attributed function. The libtest list is authoritative.
local function cursor_test(buf, row)
  local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
  for i = row, 1, -1 do
    local text = lines[i]
    local name = text:match('^%s*[%w%s%(%)_]*fn%s+([%w_]+)')
    if name then
      local indent = #(text:match('^(%s*)') or '')
      for j = i + 1, row do
        if lines[j]:match('^%s*}') and #(lines[j]:match('^(%s*)') or '') <= indent and j < row then return end
      end
      for j = i - 1, 1, -1 do
        local before = vim.trim(lines[j])
        if before:match('^#%[%s*test%s*%]') or before:match('^#%[%s*[%w_:]+::test[%s%(%]]') then return name end
        if before ~= '' and not before:match('^#%[') and not before:match('^//') then break end
      end
      return
    end
  end
end

local function target_option(target)
  for _, kind in ipairs(target.kind) do
    if kind == 'bin' or kind == 'example' or kind == 'test' or kind == 'bench' then
      return { '--' .. kind, target.name }, kind
    end
    if kind == 'lib' or kind == 'proc-macro' or kind == 'rlib' or kind == 'dylib' or kind == 'staticlib' or kind == 'cdylib' then
      return { '--lib' }, 'lib'
    end
  end
end

-- Exact Cargo entry points win. For a module, prefer the most specific target directory.
local function file_rank(entry, file)
  if file == entry then return math.huge end
  local stem = entry:match('^(.*)%.rs$')
  if stem and vim.startswith(file, stem .. '/') then return #stem end
  local dir = vim.fs.dirname(entry)
  if vim.startswith(file, dir .. '/') then
    local name = vim.fs.basename(entry)
    if name == 'main.rs' or name == 'lib.rs' or name == 'mod.rs' then return #dir end
  end
  return 0
end

local function candidates(pkg, ctx, cursor)
  local items, owners = {}, {}
  local best = 0
  local function command(args, label)
    return { label = label or table.concat(args, ' '), action = function() terminal(args, ctx.cwd) end }
  end
  for _, target in ipairs(pkg.targets) do
    local selector, kind = target_option(target)
    if selector then
      local rank = file_rank(vim.fs.normalize(target.src_path), ctx.file)
      if rank >= best then
        if rank > best then owners = {}; best = rank end
        local runnable = kind == 'bin' or (kind == 'example' and vim.tbl_contains(target.crate_types, 'bin'))
        local verb = runnable and 'run' or (kind == 'bench' and 'bench' or 'test')
        local args = vim.list_extend({ 'cargo', verb, '-p', pkg.name }, selector)
        local features = target['required-features']
        if type(features) == 'table' and #features > 0 then
          args = append(args, '--features', table.concat(features, ','))
        end
        local item = command(args, verb .. ' ' .. target.name)
        if cursor and (target.test or kind == 'test') then
          args[2] = 'test'
          item = { label = 'test ' .. cursor .. ' (' .. target.name .. ')',
            action = function() test_names(ctx, args, cursor) end }
        end
        table.insert(owners, item)
      end
    end
  end
  if #owners == 1 then
    table.insert(items, owners[1])
  elseif #owners > 1 then
    -- Cargo metadata can leave a shared module's owner ambiguous. Let the user choose on demand.
    table.sort(owners, function(a, b) return a.label < b.label end)
    table.insert(items, { label = '选择当前文件的 Cargo 目标',
      action = function() choose(owners, function(item) item.action() end) end })
  end
  local function package_command(verb, ...)
    table.insert(items, command(append({ 'cargo', verb, '-p', pkg.name }, ...)))
  end
  package_command('check', '--all-targets')
  package_command('run')
  package_command('test', '--all-targets')
  return items
end

function M.select(buf)
  buf = buf and buf ~= 0 and buf or api.nvim_get_current_buf()
  local file = vim.fs.normalize(api.nvim_buf_get_name(buf))
  local manifest = vim.fs.find('Cargo.toml', { path = vim.fs.dirname(file), upward = true, type = 'file' })[1]
  if not manifest then return notify('当前文件没有 Cargo.toml') end
  if vim.fn.executable('cargo') == 0 then return notify('找不到 cargo') end
  generation = generation + 1
  local ctx = { buf = buf, file = file, manifest = manifest, cwd = vim.fs.dirname(manifest), id = generation }
  local cursor = cursor_test(buf, api.nvim_win_get_cursor(0)[1])
  cargo({ 'cargo', 'metadata', '--format-version', '1', '--no-deps', '--manifest-path', manifest }, ctx, function(stdout)
    local ok, meta = pcall(vim.json.decode, stdout)
    if not ok then return notify('无法读取 Cargo metadata') end
    ctx.cwd = meta.workspace_root
    for _, pkg in ipairs(meta.packages) do
      if vim.fs.normalize(pkg.manifest_path) == ctx.manifest then
        choose(candidates(pkg, ctx, cursor), function(item) item.action() end)
        return
      end
    end
    notify('当前文件不属于此工作区中的 Cargo 包')
  end)
end
return M
