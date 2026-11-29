#!/bin/zsh
# Run on the NEW Mac. Unpacks an archive from export.sh into $HOME.
# A file that exists and differs is moved to <file>.pre-import first. Env files never overwrite.
# Safe to run again: run it once after the shell step and once after cloning the repos.
# Usage: import.sh <archive.tar.gz>
set -euo pipefail
setopt null_glob

ARCHIVE=${1:?usage: import.sh <archive.tar.gz>}
X=$HOME/.mac-setup-import
rm -rf "$X"; mkdir -p "$X"; chmod 700 "$X"
tar -xzf "$ARCHIVE" -C "$X"
copied=0 same=0 env_new=0 env_wait=()

# Config files.
cd "$X/home"
find . -type f | while read -r f; do
  rel=${f#./}; dst=$HOME/$rel
  if [[ -e $dst ]] && cmp -s "$f" "$dst"; then same=$((same+1)); continue; fi
  [[ -e $dst ]] && mv "$dst" "$dst.pre-import"
  mkdir -p "${dst:h}"; cp -p "$f" "$dst"; copied=$((copied+1))
done
chmod 600 $HOME/.claude/api-env.json 2>/dev/null || true

# Env files, only into repos that are already cloned.
if [[ -d $X/meta/env ]]; then
  cd "$X/meta/env"
  for repo in *(/); do
    if [[ ! -d $HOME/Projects/$repo ]]; then env_wait+=$repo; continue; fi
    find "$repo" -type f | while read -r f; do
      [[ -e $HOME/Projects/$f ]] && continue
      mkdir -p "$HOME/Projects/${f:h}"; cp -p "$f" "$HOME/Projects/$f"; env_new=$((env_new+1))
    done
  done
fi

# Links under ~/.agents.
if [[ -s $X/meta/agents-links.tsv ]]; then
  while IFS=$'\t' read -r link target; do
    [[ -e $HOME/$link || -L $HOME/$link ]] && continue
    mkdir -p "$HOME/${link:h}"; ln -s "$target" "$HOME/$link"
  done < "$X/meta/agents-links.tsv"
fi

# The LLM proxy key: move it from the old .zshrc into the placeholder without printing it.
if grep -q '__ASK_USER__' ~/.zshrc 2>/dev/null; then
  old=$(grep -m1 '^export HIREEZ_LLM_PROXY_API_KEY=' "$X/meta/zshrc.old" || true)
  if [[ -n $old ]]; then
    awk -v line="$old" '/^export HIREEZ_LLM_PROXY_API_KEY=__ASK_USER__$/ {print line; next} {print}' \
      ~/.zshrc > ~/.zshrc.tmp && mv ~/.zshrc.tmp ~/.zshrc
    echo "set HIREEZ_LLM_PROXY_API_KEY from the old .zshrc"
  fi
fi

# VS Code extensions.
if command -v code >/dev/null && [[ -s $X/meta/vscode-extensions.txt ]]; then
  have=$(code --list-extensions)
  while read -r ext; do
    print -r -- "$have" | grep -qixF "$ext" || code --install-extension "$ext" >/dev/null
  done < "$X/meta/vscode-extensions.txt"
fi

echo "config files: $copied copied, $same already the same"
echo "env files: $env_new copied"
(( ${#env_wait} )) && echo "env files waiting for a clone: ${env_wait[*]}"
echo "unpacked to $X (restore-agents.sh reads meta/ from there; delete it when setup is done)"
