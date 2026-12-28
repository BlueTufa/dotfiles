#!/usr/bin/env bash
#
# First-time adoption of an EXISTING environment into chezmoi.
#
# Use this on a machine that already has dotfiles in place (real
# files, or symlinks created by the old installer.sh) and where
# chezmoi has not been initialized yet. It:
#   1. Installs chezmoi if it is not already present.
#   2. Initializes a fresh, empty chezmoi source directory.
#   3. Adopts the live dotfiles listed below with
#      `chezmoi add --follow`, which dereferences legacy symlinks
#      and stores their contents in the source state.
#
# It deliberately does NOT apply anything: review with
# `chezmoi diff` first, then run `chezmoi apply` yourself. After
# that, put the source directory under version control, e.g.:
#   chezmoi cd && git init && git add -A && git commit -m "Adopt dotfiles"
#
# Refuses to run if chezmoi already manages any entries.

set -euo pipefail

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
    sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "$HOME/.local/bin"
    export PATH="$HOME/.local/bin:$PATH"
  fi

  command -v chezmoi >/dev/null 2>&1 || {
    echo "chezmoi installation failed; install it manually and re-run." >&2
    exit 1
  }
}

add_target() {
  # Adopt $1 into the source state if it exists; skip quietly-ish
  # otherwise. --follow dereferences legacy symlinks instead of
  # recording them. Parent directories must be present in the
  # source state first (see ensure_source_parents).
  if [[ -e $1 || -L $1 ]]; then
    chezmoi add --follow --quiet "$1"
    echo "adopted $1"
  else
    echo "skipping (not found): $1"
  fi
}

# `chezmoi add --follow` on a nested path fails until the parent
# directory is already in the source state, but `chezmoi add` on
# a directory recurses into its contents (and ~/.config contains
# the protected ~/.config/chezmoi). So create just the empty
# source containers for the parent directories instead; adding a
# file under one then works, and no sibling files or subdirs
# (plugged/, .exportsLocal, ...) are swept up.
ensure_source_parents() {
  local src
  src="$(chezmoi source-path)"
  mkdir -p \
    "$src/dot_zsh" \
    "$src/dot_config/nvim/lua" \
    "$src/dot_config/fastfetch" \
    "$src/dot_ipython/profile_default"
  if [[ "$(uname)" == "Darwin" ]]; then
    mkdir -p "$src/Library/KeyBindings"
  fi
}

ensure_chezmoi

if [[ -n "$(chezmoi managed 2>/dev/null || true)" ]]; then
  echo "chezmoi already manages entries; refusing to re-initialize." >&2
  echo "If this is a new clone of this repository, run ./installer.sh instead." >&2
  exit 1
fi

chezmoi init

ensure_source_parents

add_target ~/.zshrc
add_target ~/.zsh/.aliases
add_target ~/.zsh/.exports
add_target ~/.zsh/.functions
add_target ~/.gitconfig
add_target ~/.config/starship.toml
add_target ~/.config/fastfetch/config.jsonc
# Only the hand-written config is adopted. ~/.config/nvim/plugged
# is vim-plug-managed and is deliberately not added, so do not
# use `chezmoi add --recursive ~/.config/nvim` here.
add_target ~/.config/nvim/init.lua
add_target ~/.config/nvim/lua/plugins.lua
add_target ~/.ipython/profile_default/ipython_config.py

if [[ "$(uname)" == "Darwin" ]]; then
  add_target ~/Library/KeyBindings/DefaultKeyBinding.dict
fi

# Note: ~/.zsh/.exportsLocal and ~/.ipython/profile_default/startup/*
# are machine-local by design and are never adopted.

echo
echo "Done. Next steps:"
echo "  1. chezmoi diff      # review what applying would change"
echo "  2. chezmoi apply     # replaces former symlinks with managed files;" 
echo "                      # prompts per conflict (use --force once reviewed)"
echo "  3. chezmoi cd && git init && git add -A && git commit -m 'Adopt dotfiles'"
