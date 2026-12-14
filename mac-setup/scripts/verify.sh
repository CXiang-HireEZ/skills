#!/bin/zsh -l
# Prints one line per tool: OK with its version, or MISSING. Run in a login shell so ~/.zprofile loads.
source ~/.zshrc >/dev/null 2>&1 || true
[[ -s "$HOME/.nvm/nvm.sh" ]] && source "$HOME/.nvm/nvm.sh"

check() {  # check <name> <command...>
  local name=$1; shift
  local out
  if out=$("$@" 2>/dev/null | head -1) && [[ -n $out ]]; then
    printf "OK       %-14s %s\n" "$name" "$out"
  else
    printf "MISSING  %s\n" "$name"
  fi
}

check brew     brew --version
check uv       uv --version
check python   python3 --version
check nvm      nvm --version
check node     node --version
check npm      npm --version
check git      git --version
check gh       gh --version
check aws      aws --version
check java     java --version
check psql     psql --version
check acli     acli --version
check tmux     tmux -V
check claude   claude --version
check codex    codex --version
check docker   docker --version
check redis    redis-cli ping
check gh-auth  gh auth status --active
check ssh-key  ls ~/.ssh/id_ed25519.pub
check omz      ls -d ~/.oh-my-zsh
echo "node default: $(nvm alias default 2>/dev/null)"
brew bundle check --file="${0:A:h}/../Brewfile" --verbose 2>&1 | tail -20
