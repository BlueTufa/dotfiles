# BlueTufa dotfiles Repository
![GitHub Workflow Status](https://github.com/BlueTufa/dotfiles/actions/workflows/ci.yml/badge.svg)
![GitHub pull requests](https://img.shields.io/github/issues-pr/BlueTufa/dotfiles)

## Contents
A collection of zsh, Neovim, starship, fastfetch, and IPython dotfiles, managed with [chezmoi](https://www.chezmoi.io/). This configuration is intended to work cross-platform between macOS and Linux, although Linux compatibility will vary widely.

## Chezmoi

The repository root **is** the chezmoi source directory. There are no symlinks: `chezmoi apply` writes regular files into the home directory from the `dot_*` entries in this repo, and `.chezmoiignore` keeps everything else (scripts, notes, legacy configs) out of the home directory.

| Source file | Applied to |
| --- | --- |
| `dot_zshrc` | `~/.zshrc` |
| `dot_zsh/dot_{aliases,exports,functions}` | `~/.zsh/.{aliases,exports,functions}` |
| `dot_gitconfig` | `~/.gitconfig` |
| `dot_config/starship.toml` | `~/.config/starship.toml` |
| `dot_config/fastfetch/config.jsonc` | `~/.config/fastfetch/config.jsonc` |
| `dot_config/nvim/init.lua`, `dot_config/nvim/lua/plugins.lua` | `~/.config/nvim/...` |
| `dot_ipython/profile_default/ipython_config.py` | `~/.ipython/profile_default/ipython_config.py` |
| `Library/KeyBindings/DefaultKeyBinding.dict` | `~/Library/KeyBindings/...` (macOS only) |

Daily use:

```bash
chezmoi edit ~/.zshrc    # edit the source file; applied on save
chezmoi diff             # preview changes before applying
chezmoi status           # see what's out of sync
chezmoi add ~/.newfile   # adopt a live file into the source
chezmoi cd               # open the source directory in $SHELL
```

### New environment

Clone this repository and run the installer from the clone:

```bash
git clone https://github.com/BlueTufa/dotfiles.git ~/src/dotfiles
cd ~/src/dotfiles
./installer.sh [--sync-brew] [--sync-macos]
```

The installer installs chezmoi if needed (Homebrew on macOS, the official installer elsewhere), points chezmoi at this checkout via `sourceDir` in `~/.config/chezmoi/chezmoi.toml`, and runs `chezmoi apply`. One-shot scripts in `.chezmoiscripts/` install oh-my-zsh (with the autosuggestions and syntax-highlighting plugins) and vim-plug + `:PlugInstall` on first run. It is idempotent — safe to re-run.

- `--sync-brew` (macOS only): `brew bundle --cleanup` using the [Brewfile](Brewfile).
- `--sync-macos` (macOS only): run [macos.sh](macos.sh) (system defaults).

Package dependencies are declared in the [Brewfile](Brewfile) (macOS) and [nix/home.nix](nix/home.nix) (Nix/home-manager); both include `chezmoi`, `fastfetch`, `starship`, and `neovim`.

### Existing environment (first-time adoption)

If the machine already has dotfiles in place — real files, or symlinks from the old installer — run:

```bash
./bootstrap-chezmoi.sh
```

This initializes a fresh chezmoi source (`~/.local/share/chezmoi`) and adopts the live files listed above with `chezmoi add --follow`, which dereferences legacy symlinks instead of recording them. It does not apply anything: review with `chezmoi diff`, then run `chezmoi apply` (it will prompt for each former symlink; use `--force` once reviewed), then put the source under version control:

```bash
chezmoi cd && git init && git add -A && git commit -m "Adopt dotfiles"
```

Note that `~/.config/nvim/plugged/` (vim-plug-managed) and machine-local files such as `~/.zsh/.exportsLocal` are deliberately never adopted.

### macOS KeyBindings

`~/Library/KeyBindings/DefaultKeyBinding.dict` is managed by chezmoi like any other dotfile. It is macOS-only: `.chezmoiignore.tmpl` excludes `Library/KeyBindings` on any other OS, and `chezmoi apply` creates the `~/Library/KeyBindings/` directory as needed.

### ZSH support

The ZSH support initializes the prompt with starship and sources the files in `~/.zsh/`. The one-shot `.chezmoiscripts/run_once_before_install-oh-my-zsh.sh` installs oh-my-zsh; it is left unattended, so to make zsh the default shell run:

```bash
chsh -s "$(which zsh)" "$(whoami)"
```

#### Preferred font (iTerm2, MacOS only)
```bash
brew install font-meslo-lg-nerd-font
#or simply, from this directory:
brew bundle
```

### Neovim support

The Neovim configuration is managed by chezmoi (`dot_config/nvim/`). On first apply, `.chezmoiscripts/run_once_after_install-nvim.sh` installs vim-plug and runs `:PlugInstall` headlessly. If you add a plugin to `dot_config/nvim/init.lua`, run `:PlugInstall` yourself.

### IPython

`dot_ipython/profile_default/ipython_config.py` is managed by chezmoi. Install IPython itself with your Python environment, e.g. `pip install ipython` (pyenv-managed Python).

### Legacy configs

`fish/`, `nushell/`, `themes/`, and `vscode/` remain in the repository for reference but are not managed by chezmoi and are no longer installed by `installer.sh`.

### Thoughts on sharing dotfiles
Dotfiles are a highly personal thing and will vary widely based on an individual, their current job role and daily workflow.  I am mostly sharing these because I've had a lot of requests over the years for, "how did you get x,y,z to work?"  I expect them to be used as a starting point rather than an end-to-end solution.

The most common usage scenario for these dotfiles would be for you to fork this repo, make any tweaks to your fork as you see fit.  If you make an improvement or bug fix that you would like to share, please open a PR against this repo.

### Note on bugs
If you find a bug and it's obvious, please just open a PR.  If you find a bug and it's not obvious or you hope for me to fix it, please use the GitHub issues feature for this branch located here: https://github.com/BlueTufa/dotfiles/issues.

### Security
An effort has been made to omit any personally identifiable information, as well as employer names, project names, and user id's.

Do not commit secrets into the chezmoi source. For machine-local values, keep them in files that are never added, such as `~/.zsh/.exportsLocal` (sourced by `dot_zshrc` via its `~/.zsh/.{exports*,...}` glob, but never `chezmoi add`ed). For secrets that must travel with the source, use encrypted files, e.g. `chezmoi add --encrypt ~/.config/secret`, with an age key kept off this repository.

If you discover anything that is of a privacy or security concern please report using the [Issue tracker](https://github.com/BlueTufa/dotfiles/issues) or contact mailto:github@bluetufa.com.  The security policy is [here](https://github.com/BlueTufa/dotfiles/security).
