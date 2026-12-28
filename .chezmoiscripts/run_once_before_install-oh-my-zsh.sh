#!/usr/bin/env bash
# Install oh-my-zsh and its plugins, once, before the first apply.
# Guarded so re-running (e.g. after the run-once state is lost) is a
# no-op when oh-my-zsh is already present. The --unattended flag
# leaves the login shell unchanged; use `chsh -s "$(which zsh)"`
# afterwards if you want zsh as the default shell.
set -euo pipefail

if [[ -d "$HOME/.oh-my-zsh" ]]; then
  exit 0
fi

sh -c "$(curl -fsSL https://raw.githubusercontent.com/robbyrussell/oh-my-zsh/master/tools/install.sh)" "" --unattended

ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
[[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]] || \
  git clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
[[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]] || \
  git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"

mkdir -p "$HOME/.zsh"
