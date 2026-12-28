#!/usr/bin/env bash
#
# Enlist a fresh environment with this repository's dotfiles.
#
# The repository root is the chezmoi source directory. This script:
#   1. Installs chezmoi if it is not already present
#      (Homebrew on macOS, the official installer elsewhere).
#   2. Points chezmoi at this checkout (sourceDir in
#      ~/.config/chezmoi/chezmoi.toml).
#   3. Applies the source state: dotfiles are written as regular
#      files (no symlinks, no backups). One-shot .chezmoiscripts
#      install oh-my-zsh and vim-plug / :PlugInstall on first run.
#
# Usage (from a clone of this repository):
#   ./installer.sh [--sync-brew] [--sync-macos]
#
#   --sync-brew   macOS only: `brew bundle --cleanup` (Brewfile)
#   --sync-macos  macOS only: run ./macos.sh (system defaults)
#
# Idempotent: safe to run many times. On an environment that already
# has dotfiles in place, run ./bootstrap-chezmoi.sh first instead.

set -euo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

ensure_chezmoi() {
  if command -v chezmoi >/dev/null 2>&1; then
    return 0
  fi

  echo "chezmoi not found; installing..."
  if [[ "$(uname)" == "Darwin" ]]; then
    if ! command -v brew >/dev/null 2>&1; then
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi
    brew install chezmoi
  else
    # Installs to ~/.local/bin (see https://www.chezmoi.io/install/).
    sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "$HOME/.local/bin"
    export PATH="$HOME/.local/bin:$PATH"
  fi

  command -v chezmoi >/dev/null 2>&1 || {
    echo "chezmoi installation failed; install it manually and re-run." >&2
    exit 1
  }
}

ensure_chezmoi

# Point chezmoi at this checkout unless it already does. (chezmoi
# init -S only affects that invocation, so the source directory is
# persisted in chezmoi.toml instead; other settings there are
# left untouched.)
ensure_source_dir() {
  if [[ "$(chezmoi source-path 2>/dev/null || true)" == "$SOURCE_DIR" ]]; then
    return 0
  fi
  mkdir -p "$HOME/.config/chezmoi"
  if [[ -f "$HOME/.config/chezmoi/chezmoi.toml" ]] && grep -Eq '^[[:space:]]*sourceDir[[:space:]]*=' "$HOME/.config/chezmoi/chezmoi.toml"; then
    sed -i.bak -E "s|^[[:space:]]*sourceDir[[:space:]]*=.*|sourceDir = \"$SOURCE_DIR\"|" "$HOME/.config/chezmoi/chezmoi.toml"
    rm -f "$HOME/.config/chezmoi/chezmoi.toml.bak"
  else
    printf 'sourceDir = "%s"\n' "$SOURCE_DIR" >> "$HOME/.config/chezmoi/chezmoi.toml"
  fi
}

ensure_source_dir

mkdir -p ~/src/bin ~/.config
touch ~/.hushlogin

if [[ "$(uname)" == "Darwin" ]]; then
  for arg in "$@"; do
    if [[ "$arg" == "--sync-brew" ]]; then
      (cd "$SOURCE_DIR" && brew bundle --cleanup)
      break
    fi
  done
  for arg in "$@"; do
    if [[ "$arg" == "--sync-macos" ]]; then
      "$SOURCE_DIR/macos.sh"
      break
    fi
  done
fi

# --no-pager: apply must never stop at a pager prompt, even when
# run from an interactive terminal or CI.
chezmoi apply --no-pager
