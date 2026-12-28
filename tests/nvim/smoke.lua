-- Headless smoke tests for dot_config/nvim/init.lua + dot_config/nvim/lua/plugins.lua.
--
-- Run via tests/nvim/run.sh, which creates the fixtures under
-- NVIM_TEST_WORK and invokes this file once per mode:
--   default          options, keymaps, plugin setup, buffer switching,
--                    stray .py file enables nothing
--   ssh              SSH_* set: OSC 52 clipboard is installed
--   python           stub pyright-langserver + venv Python: project
--                    detection enables pyright and debugpy
--   python-missing   minimal PATH (no pyright/debugpy/python3): project
--                    detection warns once per tool and enables nothing
--
-- Real plugins are stubbed via package.preload and a stub vim-plug /
-- colorscheme on the runtimepath, so no plugins, pyright, or debugpy
-- need to be installed. See tests/nvim/README.md.

local root = os.getenv('NVIM_TEST_ROOT') or error('NVIM_TEST_ROOT is not set')
local mode = os.getenv('NVIM_TEST_MODE') or 'default'
local work = os.getenv('NVIM_TEST_WORK') or error('NVIM_TEST_WORK is not set')

local failures = 0

local function finish()
  if failures > 0 then
    print(('FAIL: %d test(s) failed (mode: %s)'):format(failures, mode))
    vim.cmd('cquit 1')
  end
  print(('PASS: all tests passed (mode: %s)'):format(mode))
  vim.cmd('qa!')
end

local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    print('ok - ' .. name)
  else
    failures = failures + 1
    print('not ok - ' .. name .. ': ' .. tostring(err))
  end
end

local function eq(actual, expected, what)
  if actual ~= expected then
    error((what or 'value') .. ': expected ' .. vim.inspect(expected) .. ', got ' .. vim.inspect(actual), 2)
  end
end

local function truthy(value, what)
  if not value then
    error((what or 'value') .. ': expected a truthy value, got ' .. vim.inspect(value), 2)
  end
end

local function contains(haystack, needle, what)
  truthy(type(haystack) == 'string' and haystack:find(needle, 1, true),
    (what or haystack or '<nil>') .. ' should contain ' .. needle)
end

-- Recorded calls into stubbed plugin modules.
local recorded = {
  cmp_setup = {},
  cmp_cmdline = {},
  lualine = {},
  treesitter = {},
  dapui_setup = {},
  dapui_calls = {},
}

package.preload['cmp'] = function()
  local cmp = {}
  -- Like real nvim-cmp, cmp.setup is a callable table carrying .cmdline.
  cmp.setup = setmetatable({}, {
    __call = function(_, opts)
      table.insert(recorded.cmp_setup, opts)
    end,
  })
  cmp.setup.cmdline = function(filetype, opts)
    table.insert(recorded.cmp_cmdline, { filetype = filetype, opts = opts })
  end
  cmp.config = {
    -- Return the source groups exactly as passed, so tests can inspect them.
    sources = function(...)
      return { ... }
    end,
    window = {},
  }
  -- Like cmp.setup, cmp.mapping is callable and carries sub-tables.
  cmp.mapping = setmetatable({
    preset = {
      insert = function(mappings) return mappings end,
      cmdline = function() return {} end,
    },
    scroll_docs = function(n) return { kind = 'scroll_docs', n = n } end,
    complete = function() return { kind = 'complete' } end,
    abort = function() return { kind = 'abort' } end,
    confirm = function(opts) return { kind = 'confirm', opts = opts } end,
  }, {
    __call = function(_, fn, modes)
      return { kind = 'mapping', fn = fn, modes = modes }
    end,
  })
  cmp.visible = function() return false end
  cmp.select_next_item = function() end
  cmp.select_prev_item = function() end
  return cmp
end

package.preload['cmp_nvim_lsp'] = function()
  return {
    default_capabilities = function()
      return { textDocument = { completion = { __stub = true } } }
    end,
  }
end

package.preload['lualine'] = function()
  return {
    setup = function(opts)
      table.insert(recorded.lualine, opts)
    end,
  }
end

package.preload['nvim-treesitter.configs'] = function()
  return {
    setup = function(opts)
      table.insert(recorded.treesitter, opts)
    end,
  }
end

package.preload['dap'] = function()
  return {
    adapters = {},
    configurations = {},
    listeners = {
      after = { event_initialized = {} },
      before = { event_terminated = {}, event_exited = {} },
    },
    continue = function() end,
    step_over = function() end,
    step_into = function() end,
    step_out = function() end,
    terminate = function() end,
    toggle_breakpoint = function() end,
  }
end

package.preload['dapui'] = function()
  return {
    setup = function(opts)
      table.insert(recorded.dapui_setup, opts)
    end,
    open = function() table.insert(recorded.dapui_calls, 'open') end,
    close = function() table.insert(recorded.dapui_calls, 'close') end,
    toggle = function() table.insert(recorded.dapui_calls, 'toggle') end,
  }
end

-- Capture notifications instead of printing them, so tests can assert
-- that the Python gating warns (once) and stays silent otherwise.
local notifications = {}
vim.notify = function(msg)
  table.insert(notifications, msg)
end

-- Load the real config against the stubs.
vim.opt.rtp:append(root .. '/dot_config/nvim')
vim.opt.rtp:append(root .. '/tests/nvim/stubs')
vim.cmd('filetype on')
vim.g.std_in = 1 -- StartUp() must not try to open (stubbed-away) NERDTree

test('config loads without error', function()
  local ok, err = pcall(dofile, root .. '/dot_config/nvim/init.lua')
  if not ok then
    error(err, 0)
  end
end)
if failures > 0 then
  finish()
end

local function keymap(lhs, mode_name)
  return vim.fn.maparg(lhs, mode_name, false, true)
end

test('options are set as configured', function()
  eq(vim.o.tabstop, 2, 'tabstop')
  eq(vim.o.shiftwidth, 2, 'shiftwidth')
  eq(vim.o.softtabstop, 2, 'softtabstop')
  eq(vim.o.expandtab, true, 'expandtab')
  eq(vim.o.number, true, 'number')
  eq(vim.o.ignorecase, true, 'ignorecase')
  eq(vim.o.smartcase, true, 'smartcase')
  eq(vim.o.hlsearch, true, 'hlsearch')
  eq(vim.o.incsearch, true, 'incsearch')
  eq(vim.o.hidden, true, 'hidden')
  eq(vim.o.swapfile, false, 'swapfile')
  eq(vim.o.backup, false, 'backup')
  eq(vim.o.undofile, true, 'undofile')
  eq(vim.o.signcolumn, 'yes', 'signcolumn')
  eq(vim.o.scrolloff, 8, 'scrolloff')
  eq(vim.o.sidescrolloff, 8, 'sidescrolloff')
  eq(vim.o.splitbelow, true, 'splitbelow')
  eq(vim.o.splitright, true, 'splitright')
  eq(vim.o.termguicolors, true, 'termguicolors')
  eq(vim.o.updatetime, 300, 'updatetime')
  eq(vim.o.wrap, false, 'wrap')
  eq(vim.o.cmdheight, 2, 'cmdheight')
  contains(vim.o.clipboard, 'unnamedplus', 'clipboard')
end)

test('keymaps are registered', function()
  contains(keymap('<C-n>', 'n').rhs, 'SwitchToNextBuffer(1)', '<C-n>')
  contains(keymap('<C-p>', 'n').rhs, 'SwitchToNextBuffer(-1)', '<C-p>')
  contains(keymap('gt', 'n').rhs, 'NERDTreeToggle', 'gt')
  -- String form of maparg normalizes this to <C-W>w; the dict rhs is <C-w>w.
  contains(vim.fn.maparg('<leader>w', 'n'), '<C-W>w', '<leader>w')
  -- Function-valued mappings have no rhs; only assert they exist.
  for _, lhs in ipairs({ 'gd', 'gy', 'gi', 'gr', 'K', '<leader>rn', '<leader>f', '<leader>o', '<leader>p' }) do
    truthy(next(keymap(lhs, 'n')), lhs .. ' keymap')
  end
  truthy(next(keymap('<Esc>', 't')), 'terminal <Esc> keymap')
end)

test('global functions and autocmds exist', function()
  eq(type(SwitchToNextBuffer), 'function', 'SwitchToNextBuffer')
  eq(type(StartUp), 'function', 'StartUp')
  truthy(#vim.api.nvim_get_autocmds({ event = 'VimResized' }) > 0, 'VimResized autocmd')
  truthy(#vim.api.nvim_get_autocmds({ event = 'VimEnter' }) > 0, 'VimEnter autocmd')
  truthy(#vim.api.nvim_get_autocmds({ event = 'FileType', pattern = 'python' }) > 0, 'FileType python autocmd')
  -- With std_in set, StartUp() is a no-op and must not error.
  local ok, err = pcall(StartUp)
  if not ok then
    error(err, 0)
  end
end)

test('plugin setup calls are made', function()
  eq(#recorded.cmp_setup, 1, 'cmp.setup call count')
  local sources = recorded.cmp_setup[1].sources
  eq(sources[1][1].name, 'nvim_lsp', 'first completion group[1]')
  eq(sources[1][2].name, 'vsnip', 'first completion group[2]')
  eq(sources[2][1].name, 'buffer', 'second completion group[1]')
  eq(sources[2][2].name, 'path', 'second completion group[2]')
  eq(type(recorded.cmp_setup[1].snippet.expand), 'function', 'cmp snippet expand')
  eq(#recorded.cmp_cmdline, 2, 'cmp.setup.cmdline call count')
  eq(#recorded.lualine, 1, 'lualine.setup call count')
  eq(recorded.lualine[1].options.theme, 'auto', 'lualine theme')
  eq(#recorded.treesitter, 1, 'nvim-treesitter.setup call count')
  eq(recorded.treesitter[1].highlight.enable, true, 'treesitter highlight')
  eq(recorded.treesitter[1].indent.enable, true, 'treesitter indent')
end)

if mode == 'ssh' then
  test('SSH sessions get the OSC 52 clipboard', function()
    eq(vim.g.clipboard and vim.g.clipboard.name, 'OSC 52', 'clipboard provider')
    eq(type(vim.g.clipboard.copy['+']), 'function', 'OSC 52 copy +')
    eq(type(vim.g.clipboard.paste['*']), 'function', 'OSC 52 paste *')
  end)
  finish()
end

test('no OSC 52 clipboard outside SSH', function()
  eq(vim.g.clipboard, nil, 'vim.g.clipboard')
end)

test('SwitchToNextBuffer moves, wraps, and skips help buffers', function()
  vim.cmd('silent! %bwipeout!')
  local first = vim.api.nvim_get_current_buf()
  vim.bo[first].filetype = 'lua'
  local help = vim.api.nvim_create_buf(true, true)
  vim.bo[help].filetype = 'help'
  local second = vim.api.nvim_create_buf(true, true)
  vim.bo[second].filetype = 'lua'
  vim.api.nvim_set_current_buf(first)

  SwitchToNextBuffer(1)
  eq(vim.api.nvim_get_current_buf(), second, 'next skips the help buffer')
  SwitchToNextBuffer(1)
  eq(vim.api.nvim_get_current_buf(), first, 'next wraps to the first buffer')
  SwitchToNextBuffer(-1)
  eq(vim.api.nvim_get_current_buf(), second, 'previous wraps and skips the help buffer')
  SwitchToNextBuffer(-1)
  eq(vim.api.nvim_get_current_buf(), first, 'previous returns to the first buffer')
end)

local function edit(path)
  vim.cmd('edit ' .. vim.fn.fnameescape(path))
end

test('pyright and debugpy are not enabled on startup', function()
  eq(vim.lsp.is_enabled('pyright'), false, 'pyright enabled at startup')
  eq(package.loaded['dap'], nil, 'dap should not be loaded at startup')
end)

test('a stray .py file outside a project enables nothing', function()
  edit(work .. '/stray/stray.py')
  eq(vim.lsp.is_enabled('pyright'), false, 'pyright enabled for stray file')
  eq(package.loaded['dap'], nil, 'dap loaded for stray file')
  eq(#notifications, 0, 'warnings for stray file')
end)

if mode == 'python' then
  test('a Python project enables pyright and debugpy', function()
    edit(work .. '/proj/sub/main.py')
    eq(vim.lsp.is_enabled('pyright'), true, 'pyright enabled in project')
    local cfg = vim.lsp.config['pyright']
    truthy(cfg, 'pyright config')
    eq(cfg.cmd[1], 'pyright-langserver', 'pyright cmd')
    eq(cfg.settings.python.pythonPath, work .. '/proj/.venv/bin/python', 'pyright pythonPath')
    eq(cfg.settings.python.analysis.typeCheckingMode, 'basic', 'pyright typeCheckingMode')

    local dap = package.loaded['dap']
    truthy(dap, 'dap loaded in project')
    eq(dap.adapters.python.type, 'executable', 'dap adapter type')
    eq(dap.adapters.python.command, work .. '/proj/.venv/bin/python', 'dap adapter command')
    eq(dap.adapters.python.args[1], '-m', 'dap adapter args[1]')
    eq(dap.adapters.python.args[2], 'debugpy.adapter', 'dap adapter args[2]')
    local names = {}
    for _, config in ipairs(dap.configurations.python) do
      table.insert(names, config.name)
    end
    eq(#names, 2, 'dap python configuration count')
    eq(names[1], 'Launch file', 'dap configuration[1]')
    eq(names[2], 'Launch pytest file', 'dap configuration[2]')
    eq(#recorded.dapui_setup, 1, 'dapui.setup call count')
    truthy(next(keymap('<F9>', 'n')), '<F9> keymap in project')
    truthy(next(keymap('<Leader>dd', 'n')), '<Leader>dd keymap in project')
  end)

  test('opening a second file in the same project is a no-op', function()
    edit(work .. '/proj/sub/other.py')
    eq(vim.lsp.is_enabled('pyright'), true, 'pyright still enabled')
    eq(#notifications, 0, 'warnings on second file')
  end)
elseif mode == 'python-missing' then
  test('missing pyright/debugpy warns once per project', function()
    edit(work .. '/proj-missing/main.py')
    eq(vim.lsp.is_enabled('pyright'), false, 'pyright enabled without pyright-langserver')
    eq(package.loaded['dap'], nil, 'dap loaded without debugpy')
    eq(#notifications, 2, 'one warning per missing tool')
    local joined = table.concat(notifications, '\n')
    contains(joined, 'pyright-langserver', 'pyright warning')
    contains(joined, 'debugpy', 'debugpy warning')

    edit(work .. '/proj-missing/other.py')
    eq(#notifications, 2, 'second file must not re-warn')
  end)
end

finish()
