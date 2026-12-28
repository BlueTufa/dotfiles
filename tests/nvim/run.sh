#!/bin/sh
# Smoke tests for dot_config/nvim/init.lua + dot_config/nvim/lua/plugins.lua.
#
# Runs Neovim headlessly in isolated XDG directories with stubbed
# plugins (see tests/nvim/stubs and the package.preload stubs in
# smoke.lua), so it needs no real plugins, pyright, or debugpy.
# Exits non-zero if any mode fails. See tests/nvim/README.md.

set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)
NVIM_BIN=$(command -v nvim || true)
SH_BIN=$(command -v sh || true)

if [ -z "$NVIM_BIN" ]; then
  echo "error: nvim not found in PATH" >&2
  exit 1
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/nvim-smoke.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM

# Keep the test run away from the user's real config/state.
export XDG_CONFIG_HOME="$WORK/config"
export XDG_STATE_HOME="$WORK/state"
export XDG_DATA_HOME="$WORK/data"
export XDG_CACHE_HOME="$WORK/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"

# Syntax-check first if luac is available (the load test covers this
# too, but a parse error is clearer here).
if command -v luac >/dev/null 2>&1; then
  echo "== luac syntax check =="
  luac -p "$ROOT/dot_config/nvim/init.lua" "$ROOT/dot_config/nvim/lua/plugins.lua" "$ROOT/tests/nvim/smoke.lua" || exit 1
fi

# --- Fixtures -----------------------------------------------------------
# A .py file with no project marker anywhere above it.
mkdir -p "$WORK/stray"
printf 'print("stray")\n' > "$WORK/stray/stray.py"

# A Python project: pyproject.toml at the root, files in a subdir, and
# a stub .venv/bin/python that pretends `import debugpy` succeeds.
mkdir -p "$WORK/proj/sub" "$WORK/proj/.venv/bin"
printf '[project]\nname = "smoke-proj"\nversion = "0.1.0"\n' > "$WORK/proj/pyproject.toml"
printf 'print("main")\n' > "$WORK/proj/sub/main.py"
printf 'x = 1\n' > "$WORK/proj/sub/other.py"
printf '#!/bin/sh\nexit 0\n' > "$WORK/proj/.venv/bin/python"
chmod +x "$WORK/proj/.venv/bin/python"

# A Python project with no .venv (used with a minimal PATH, so no
# pyright, debugpy, or python3 is reachable).
mkdir -p "$WORK/proj-missing"
printf '[project]\nname = "smoke-missing"\nversion = "0.1.0"\n' > "$WORK/proj-missing/pyproject.toml"
printf 'print("main")\n' > "$WORK/proj-missing/main.py"
printf 'x = 1\n' > "$WORK/proj-missing/other.py"

# Stub pyright-langserver, put on PATH only for the python mode.
mkdir -p "$WORK/bin"
printf '#!/bin/sh\nexit 0\n' > "$WORK/bin/pyright-langserver"
chmod +x "$WORK/bin/pyright-langserver"

# Minimal PATH (nvim + sh only) for the python-missing mode.
mkdir -p "$WORK/minbin"
ln -s "$NVIM_BIN" "$WORK/minbin/nvim"
if [ -n "$SH_BIN" ]; then
  ln -s "$SH_BIN" "$WORK/minbin/sh"
fi

# --- Modes --------------------------------------------------------------
failures=0

run_mode() {
  # $1 = mode name, rest = env assignment(s) for the nvim process.
  mode=$1
  shift
  echo "== $mode =="
  if ! env -u SSH_CLIENT -u SSH_TTY -u SSH_CONNECTION \
      NVIM_TEST_ROOT="$ROOT" NVIM_TEST_MODE="$mode" NVIM_TEST_WORK="$WORK" \
      "$@" "$NVIM_BIN" --headless -i NONE -u NONE -S "$ROOT/tests/nvim/smoke.lua"; then
    failures=$((failures + 1))
    echo "mode $mode FAILED" >&2
  fi
}

run_mode default
run_mode ssh SSH_CLIENT=test
run_mode python PATH="$WORK/bin:$PATH"
run_mode python-missing PATH="$WORK/minbin"

if [ "$failures" -ne 0 ]; then
  echo "$failures mode(s) failed" >&2
  exit 1
fi
echo "All smoke modes passed."
