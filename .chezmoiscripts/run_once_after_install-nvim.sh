#!/usr/bin/env bash
# Install vim-plug and the plugins declared in
# dot_config/nvim/init.lua, once, after the nvim config has been
# applied. The nvim config itself is managed by chezmoi; this
# script only fetches the plugin manager and populates
# ~/.config/nvim/plugged (which is intentionally not managed).
set -euo pipefail

mkdir -p "$HOME/.config/nvim/lua"

if [[ ! -f "$HOME/.local/share/nvim/site/autoload/plug.vim" ]]; then
  curl -fLo "$HOME/.local/share/nvim/site/autoload/plug.vim" --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
fi

if ! command -v nvim >/dev/null 2>&1; then
  echo "nvim not found; install neovim (brew / nix) and run: nvim -c ':PlugInstall' +qa" >&2
  exit 0
fi

# --headless: apply must never open the nvim UI or wait on a pager.
nvim --headless -c 'PlugInstall' +qa || true
