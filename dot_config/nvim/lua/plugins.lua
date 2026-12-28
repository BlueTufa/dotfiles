-- Set up nvim-cmp
local cmp = require('cmp')
-- Check if the current Neovim process is running inside an SSH session
local is_ssh = os.getenv("SSH_CLIENT") ~= nil 
            or os.getenv("SSH_TTY") ~= nil 
            or os.getenv("SSH_CONNECTION") ~= nil

if is_ssh then
  vim.g.clipboard = {
    name = 'OSC 52',
    copy = {
      ['+'] = require('vim.ui.clipboard.osc52').copy('+'),
      ['*'] = require('vim.ui.clipboard.osc52').copy('*'),
    },
    paste = {
      ['+'] = require('vim.ui.clipboard.osc52').paste('+'),
      ['*'] = require('vim.ui.clipboard.osc52').paste('*'),
    },
  }
end

require("lualine").setup({
      options = {
        theme = "auto",
        section_separators = "",
        component_separators = "",
      },
    })

require'nvim-treesitter.configs'.setup {
  highlight = { enable = true },
  indent = { enable = true }
}

-- Configure nvim-cmp and LSP settings
cmp.setup({
  snippet = {
    -- REQUIRED - you must specify a snippet engine
    expand = function(args)
      vim.fn["vsnip#anonymous"](args.body) -- For `vsnip` users.
      -- require('luasnip').lsp_expand(args.body) -- For `luasnip` users.
      -- require('snippy').expand_snippet(args.body) -- For `snippy` users.
      -- vim.fn["UltiSnips#Anon"](args.body) -- For `ultisnips` users.
      -- vim.snippet.expand(args.body) -- For native neovim snippets (Neovim v0.10+)
    end,
  },
  window = {
    -- completion = cmp.config.window.bordered(),
    -- documentation = cmp.config.window.bordered(),
  },
  mapping = cmp.mapping.preset.insert({
    ['<C-b>'] = cmp.mapping.scroll_docs(-4),
    ['<C-f>'] = cmp.mapping.scroll_docs(4),
    ['<C-Space>'] = cmp.mapping.complete(),
    ['<C-e>'] = cmp.mapping.abort(),
    ['<CR>'] = cmp.mapping.confirm({ select = true }), -- Accept currently selected item. Set `select` to `false` to only confirm explicitly selected items.
    ['<Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_next_item()
      elseif vim.fn['vsnip#available'](1) == 1 then
        feedkeys(vim.api.nvim_replace_termcodes('<Plug>(vsnip-expand-or-jump)', true, true, true), '')
      else
        fallback()
      end
    end, { 'i', 's' }),
    ['<S-Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_prev_item()
      elseif vim.fn['vsnip#jumpable'](-1) == 1 then
        feedkeys(vim.api.nvim_replace_termcodes('<Plug>(vsnip-jump-prev)', true, true, true), '')
      else
        fallback()
      end
    end, { 'i', 's' }),
  }),
  sources = cmp.config.sources({
    { name = 'nvim_lsp' },
    { name = 'vsnip' }, -- For vsnip users.
    -- { name = 'luasnip' }, -- For luasnip users.
    -- { name = 'ultisnips' }, -- For ultisnips users.
    -- { name = 'snippy' }, -- For snippy users.
  }, {
    { name = 'buffer' },
    { name = 'path' },
  })
})

-- To use git you need to install the plugin petertriho/cmp-git and uncomment lines below
-- Set configuration for specific filetype.
--[[ cmp.setup.filetype('gitcommit', {
  sources = cmp.config.sources({
    { name = 'git' },
  }, {
    { name = 'buffer' },
  })
})
require("cmp_git").setup() ]]-- 

-- Use buffer source for `/` and `?` (if you enabled `native_menu`, this won't work anymore).
cmp.setup.cmdline({ '/', '?' }, {
  mapping = cmp.mapping.preset.cmdline(),
  sources = {
    { name = 'buffer' }
  }
})

-- Use cmdline & path source for ':' (if you enabled `native_menu`, this won't work anymore).
cmp.setup.cmdline(':', {
  mapping = cmp.mapping.preset.cmdline(),
  sources = cmp.config.sources({
    { name = 'path' }
  }, {
    { name = 'cmdline' }
  }),
  matching = { disallow_symbol_nonprefix_matching = false }
})

-- Set up lspconfig
local capabilities = require('cmp_nvim_lsp').default_capabilities()

-- Python support (pyright + debugpy), gated on a detected Python project.
-- Nothing Python-specific runs at startup. The FileType autocmd below
-- searches upward from the buffer for a project marker and only then
-- enables the LSP server and debugger, so opening a stray .py file
-- elsewhere does nothing and non-Python use pays no cost.
local python_markers = {
  'pyproject.toml', 'setup.py', 'setup.cfg', 'requirements.txt',
  'Pipfile', 'Pipfile.lock', 'poetry.lock', 'pyrightconfig.json',
  '.python-version',
}
local python_root_dirs = { '.venv', 'venv' }

local python_roots_seen = {}
local python_interpreters = {}
local python_dap_ui_setup = false
local python_keys_setup = false
local python_warned = {}

local function warn_once(key, message)
  if not python_warned[key] then
    python_warned[key] = true
    vim.notify(message, vim.log.levels.WARN)
  end
end

local function find_python_root(start_dir)
  -- vim.fs.find with upward = true returns the closest match first
  -- (only the closest level), so the root is its parent directory.
  local file = vim.fs.find(python_markers, { upward = true, path = start_dir, type = 'file' })[1]
  if file then
    return vim.fn.fnamemodify(file, ':p:h')
  end
  local dir = vim.fs.find(python_root_dirs, { upward = true, path = start_dir, type = 'directory' })[1]
  if dir then
    return vim.fn.fnamemodify(dir, ':h')
  end
  return nil
end

local function executable_file(path)
  return path ~= nil and path ~= '' and vim.fn.executable(path) == 1
end

local function poetry_python(root)
  if vim.fn.executable('poetry') ~= 1 then
    return nil
  end
  if vim.fn.filereadable(root .. '/pyproject.toml') ~= 1 and vim.fn.filereadable(root .. '/poetry.lock') ~= 1 then
    return nil
  end
  local result = vim.system({ 'poetry', 'env', 'info', '-p' }, { cwd = root, text = true }):wait()
  local venv = vim.fn.trim(result.stdout or '')
  if result.code ~= 0 or venv == '' then
    return nil
  end
  local python = venv .. '/bin/python'
  return executable_file(python) and python or nil
end

local function find_python_interpreter(root)
  if python_interpreters[root] ~= nil then
    return python_interpreters[root]
  end
  local found = nil
  for _, candidate in ipairs({
    root .. '/.venv/bin/python',
    root .. '/.venv/Scripts/python.exe',
    root .. '/venv/bin/python',
    root .. '/venv/Scripts/python.exe',
  }) do
    if executable_file(candidate) then
      found = candidate
      break
    end
  end
  if not found then
    found = poetry_python(root)
  end
  if not found then
    local system = vim.fn.exepath('python3')
    found = system ~= '' and system or nil
  end
  python_interpreters[root] = found
  return found
end

local function setup_pyright(root, interp)
  if vim.fn.exepath('pyright-langserver') == '' then
    warn_once('pyright', 'Python project detected (' .. root .. ') but pyright-langserver is not on PATH. Install it with: uv tool install pyright')
    return
  end
  vim.lsp.config('pyright', {
    cmd = { 'pyright-langserver', '--stdio' },
    filetypes = { 'python' },
    root_markers = vim.list_extend(vim.deepcopy(python_markers), { '.venv', 'venv', '.git' }),
    capabilities = capabilities,
    settings = {
      python = {
        pythonPath = interp,
        analysis = {
          typeCheckingMode = 'basic',
          autoSearchPaths = true,
          diagnosticMode = 'workspace',
          useLibraryCodeForTypes = true,
        },
      },
    },
  })
  vim.lsp.enable('pyright')
end

local function python_has_debugpy(interp)
  if not executable_file(interp) then
    return false
  end
  vim.fn.system({ interp, '-c', 'import debugpy' })
  return vim.v.shell_error == 0
end

local function setup_python_dap(interp)
  if not python_has_debugpy(interp) then
    warn_once('debugpy', 'Python project detected but debugpy is not importable from ' .. tostring(interp) .. '. Install it into the project environment, e.g. uv add --dev debugpy')
    return
  end
  local dap = require('dap')
  dap.adapters.python = {
    type = 'executable',
    command = interp,
    args = { '-m', 'debugpy.adapter' },
  }
  dap.configurations.python = {
    {
      type = 'python',
      request = 'launch',
      name = 'Launch file',
      program = '${file}',
      console = 'integratedTerminal',
      pythonPath = interp,
    },
    {
      type = 'python',
      request = 'launch',
      name = 'Launch pytest file',
      module = 'pytest',
      args = { '${file}' },
      console = 'integratedTerminal',
      pythonPath = interp,
    },
  }
  if not python_dap_ui_setup then
    local dapui = require('dapui')
    dapui.setup({
      layouts = {
        {
          elements = {
            { id = 'scopes', size = 0.75 },
            { id = 'breakpoints', size = 0.25 },
            { id = 'stacks', size = 0.25 },
          },
          size = 40, -- columns
          position = 'left',
        },
        {
          elements = {
            { id = 'repl', size = 0.5 },
            { id = 'console', size = 0.5 },
          },
          size = 15, -- lines
          position = 'bottom',
        },
      },
    })
    dap.listeners.after.event_initialized['dapui_config'] = function() dapui.open() end
    dap.listeners.before.event_terminated['dapui_config'] = function() dapui.close() end
    dap.listeners.before.event_exited['dapui_config'] = function() dapui.close() end
    python_dap_ui_setup = true
  end
  if not python_keys_setup then
    vim.keymap.set('n', '<F9>', function() require('dap').continue() end, { desc = 'DAP: continue' })
    vim.keymap.set('n', '<F8>', function() require('dap').step_over() end, { desc = 'DAP: step over' })
    vim.keymap.set('n', '<F19>', function() require('dap').step_into() end, { desc = 'DAP: step into' })
    vim.keymap.set('n', '<F20>', function() require('dap').step_out() end, { desc = 'DAP: step out' })
    vim.keymap.set('n', '<Leader>t', function() require('dap').terminate() end, { desc = 'DAP: terminate' })
    vim.keymap.set('n', '<Leader>b', function() require('dap').toggle_breakpoint() end, { desc = 'DAP: toggle breakpoint' })
    vim.keymap.set('n', '<Leader>dd', function() require('dapui').toggle() end, { desc = 'DAP UI: toggle' })
    python_keys_setup = true
  end
end

local function setup_python_project(bufname)
  local dir = bufname ~= '' and vim.fn.fnamemodify(bufname, ':p:h') or vim.fn.getcwd()
  local root = find_python_root(dir)
  if not root or python_roots_seen[root] then
    return
  end
  python_roots_seen[root] = true
  local interp = find_python_interpreter(root)
  setup_pyright(root, interp)
  setup_python_dap(interp)
end

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('PythonProject', { clear = true }),
  pattern = 'python',
  desc = 'Enable pyright/debugpy only inside a detected Python project',
  callback = function(ev) setup_python_project(ev.file) end,
})

-- TODO: TypeScript support

-- Navigation keybindings
vim.keymap.set("n", "gt", ":NERDTreeToggle<CR>", {silent = true})
vim.keymap.set("n", "<leader>w", "<C-w>w", { silent = true })
vim.keymap.set("n", "<leader>o", ":tab split<CR>", { silent = true })
vim.keymap.set("n", "<leader>p", ":tabclose<CR>", { silent = true })

-- LSP keybindings
local opts = { noremap = true, silent = true }
vim.keymap.set('n', 'gd', vim.lsp.buf.definition, opts)
vim.keymap.set('n', 'gy', vim.lsp.buf.type_definition, opts)
vim.keymap.set('n', 'gi', vim.lsp.buf.implementation, opts)
vim.keymap.set('n', 'gr', vim.lsp.buf.references, opts)
vim.keymap.set("n", "gb", "<C-o>", { desc = "Jump back" })
vim.keymap.set('n', 'K', vim.lsp.buf.hover, opts)
vim.keymap.set('n', '<leader>rn', vim.lsp.buf.rename, opts)
vim.keymap.set('n', '<leader>f', function() vim.lsp.buf.format { async = true } end, opts)

-- Key mappings for buffer switching
vim.api.nvim_set_keymap('n', '<C-n>', ':lua SwitchToNextBuffer(1)<CR>', {noremap = true, silent = true})
vim.api.nvim_set_keymap('n', '<C-p>', ':lua SwitchToNextBuffer(-1)<CR>', {noremap = true, silent = true})
-- Debugging keys are defined by setup_python_dap() when a Python
-- project is detected, so they do not exist outside Python buffers.

