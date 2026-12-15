#!/bin/zsh
# Phase 1 of mac-setup: Homebrew, uv, nvm. Safe to run again; each step checks first.
# Exit code 2 means a step needs the user (admin password or a GUI prompt); the message says which.
set -euo pipefail

NODE_DEFAULT=18.12.1
NODE_EXTRA=(22 24)
PY_DEFAULT=3.13
PY_EXTRA=(3.12 3.14)  # 3.14: repos that require >=3.14 would otherwise get brew's 3.15 (an awscli dependency)
NPM_GLOBALS=(typescript typescript-language-server pyright)
UV_TOOLS=(ruff)

say() { print -P "%F{cyan}==>%f $*"; }
add_line() {  # add_line <file> <line>: append once
  touch "$1"
  grep -qxF "$2" "$1" || print -r -- "$2" >> "$1"
}

# Xcode command line tools give git, make and the compilers brew needs.
if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install || true
  echo "NEEDS_USER: finish the Xcode Command Line Tools dialog, then run this script again." >&2
  exit 2
fi

# Homebrew. The installer asks for the admin password, so the user runs it.
if [[ ! -x /opt/homebrew/bin/brew ]]; then
  echo 'NEEDS_USER: run this in a terminal, then run this script again:' >&2
  echo '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"' >&2
  exit 2
fi
add_line ~/.zprofile 'eval "$(/opt/homebrew/bin/brew shellenv zsh)"'
eval "$(/opt/homebrew/bin/brew shellenv zsh)"
# Casks go to ~/Applications, also for installs made later by hand.
mkdir -p ~/Applications
add_line ~/.zprofile 'export HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"'
export HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"
say "brew $(brew --version | head -1)"

# uv: installs to ~/.local/bin and writes ~/.local/bin/env.
if [[ ! -x ~/.local/bin/uv ]]; then
  say "installing uv"
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
[[ -f ~/.local/bin/env ]] && add_line ~/.zshrc '. "$HOME/.local/bin/env"'
export PATH="$HOME/.local/bin:$PATH"
uv python install "$PY_DEFAULT" --default
for v in $PY_EXTRA; do uv python install "$v"; done
for t in $UV_TOOLS; do uv tool list | grep -q "^$t " || uv tool install "$t"; done
say "uv $(uv --version)"

# nvm: the installer is told not to edit a profile; the lines go in ~/.zprofile.
export NVM_DIR="$HOME/.nvm"
if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
  tag=$(curl -fsSL https://api.github.com/repos/nvm-sh/nvm/releases/latest | sed -n 's/.*"tag_name": *"\(v[^"]*\)".*/\1/p')
  tag=${tag:-v0.40.3}
  say "installing nvm $tag"
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$tag/install.sh" | PROFILE=/dev/null bash
fi
add_line ~/.zprofile 'export NVM_DIR="$HOME/.nvm"'
add_line ~/.zprofile '[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"'
add_line ~/.zprofile '[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"'
set +u; source "$NVM_DIR/nvm.sh"
nvm install "$NODE_DEFAULT"
for v in $NODE_EXTRA; do nvm install "$v"; done
nvm alias default "$NODE_DEFAULT"
nvm use default >/dev/null
npm install -g $NPM_GLOBALS
set -u
say "node $(node --version), npm $(npm --version)"

say "phase 1 done"
