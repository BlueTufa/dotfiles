# Neovim smoke tests

Headless smoke tests for `dot_config/nvim/init.lua` and `dot_config/nvim/lua/plugins.lua` (the chezmoi source names for `~/.config/nvim/init.lua` and `~/.config/nvim/lua/plugins.lua`).

## Run

```sh
./tests/nvim/run.sh
```

Requires Neovim >= 0.11 (`vim.lsp.config` / `vim.system` are used by
the config under test) and `sh`. `luac` is used for a syntax pre-check
when present, but is not required. No real plugins, pyright, or
debugpy need to be installed: the tests stub them (see below). The
runner uses isolated `XDG_*` directories and temp fixtures, so your
real `~/.config/nvim` is never touched.

## Modes

`run.sh` runs `smoke.lua` once per mode and fails if any mode fails:

| Mode            | Exercises                                                                 |
| --------------- | ------------------------------------------------------------------------- |
| `default`       | Config loads; options, keymaps, autocmds, plugin setup calls; `SwitchToNextBuffer` moves/wraps/skips help buffers; no OSC 52 outside SSH; a stray `.py` enables nothing |
| `ssh`           | With `SSH_CLIENT` set, `plugins.lua` installs the OSC 52 clipboard       |
| `python`        | A `pyproject.toml` project with stub `pyright-langserver` + `.venv` Python enables pyright (correct `pythonPath`) and debugpy (adapter, configs, keymaps) |
| `python-missing`| Same project, minimal `PATH` (no pyright/debugpy/python3): warns once per missing tool, enables nothing, second file does not re-warn |

## How the stubbing works

- `stubs/autoload/plug.vim` defines `plug#begin`/`plug#end`/`plug#`
  as no-ops, so `init.lua`'s plugin declarations are accepted without
  installing anything.
- `stubs/colors/ayu.vim` makes `colorscheme ayu` succeed.
- `smoke.lua` installs `package.preload` stubs for `cmp`, `cmp_nvim_lsp`,
  `lualine`, `nvim-treesitter.configs`, `dap`, and `dapui`, recording
  `setup()` calls for assertion. The `dap` stub is deliberately not
  loaded until Python-project detection runs, which the tests assert.

## Adding a test

Add a `test('name', function() ... end)` block to `smoke.lua` (use
`eq` / `truthy` / `contains` for assertions). If it needs a new
fixture or environment, extend `run.sh` and add a mode there; the
`python`/`python-missing` modes show the pattern.
