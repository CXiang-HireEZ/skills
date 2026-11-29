#!/bin/zsh
# Run on the OLD Mac. Packs personal config into one archive for import.sh on the new Mac.
# The archive holds API keys and env files: it is written with mode 600.
# Usage: export.sh [output.tar.gz]
set -euo pipefail
setopt null_glob

OUT=${1:-$HOME/Desktop/mac-setup-export-$(date +%Y%m%d).tar.gz}
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
H=$STAGE/home
M=$STAGE/meta
mkdir -p "$H" "$M"

take() {  # take <path relative to $HOME>...
  local p
  for p in "$@"; do
    [[ -e "$HOME/$p" ]] || continue
    ditto "$HOME/$p" "$H/$p"
    print -r -- "$p" >> "$M/files.txt"
  done
}

# Claude Code. settings.json loses the hooks and status line that Orca writes; Orca adds them again.
take .claude/CLAUDE.md .claude/keybindings.json .claude/api-env.json \
     .claude/settings.ant.json .claude/settings.pool.json
mkdir -p "$H/.claude"
jq '
  (if (.statusLine | tostring | test("orca/agent-hooks")) then del(.statusLine) else . end)
  | if .hooks then
      .hooks |= (map_values(map(select(tostring | test("orca/agent-hooks") | not)))
                 | with_entries(select(.value | length > 0)))
      | if .hooks == {} then del(.hooks) else . end
    else . end
' "$HOME/.claude/settings.json" > "$H/.claude/settings.json"
print -r -- .claude/settings.json >> "$M/files.txt"
for d in $HOME/.claude/projects/*/memory(/); do take "${d#$HOME/}"; done

# MCP servers, plugins and skill deployments are restored by restore-agents.sh.
jq '.mcpServers // {}
    | map_values(if (.command // "" | test("/\\.nvm/versions/node/")) then .command |= sub(".*/"; "") else . end)' \
  "$HOME/.claude.json" > "$M/mcp-servers.json"
jq '{marketplaces: (.extraKnownMarketplaces // {} | map_values(.source.repo // .source.url // .source.path)),
     plugins: (.enabledPlugins // {} | to_entries | map(select(.value) | .key))}' \
  "$HOME/.claude/settings.json" > "$M/plugins.json"
SM=$HOME/.skills-manager/bin/skills-manager-cli
# Deployments go by id, because two library skills can share a name. A skill that sits in
# ~/.claude/skills outside Skills Manager counts as deployed to claude_code.
if [[ -x $SM ]]; then
  "$SM" --json skills list | jq --args '
    ($ARGS.positional) as $dirs
    | [.[] | select(.deployed_to | index("claude_code")) | .name] as $cc
    | [.[] | {id, name, deployed_to: (.deployed_to
        + (if (.name | IN($dirs[])) and (.name | IN($cc[]) | not) then ["claude_code"] else [] end))}]
  ' $(cd ~/.claude/skills && print -l *(/:t) *(@:t)) > "$M/skill-deployments.json"
fi

# Links under ~/.agents (AGENTS.md and shared skill links), as "link<TAB>target".
if [[ -d $HOME/.agents ]]; then
  find "$HOME/.agents" -maxdepth 2 -type l | while read -r l; do
    print -r -- "${l#$HOME/}	$(readlink "$l")"
  done > "$M/agents-links.tsv"
fi

# Codex. auth.json is left out: the user signs in again. hooks.json is Orca's.
take .codex/config.toml .codex/AGENTS.md .codex/rules

# Shell, git, AWS (config only, never credentials), editors and terminals.
take .gitconfig .aws/config \
     .config/zed/settings.json .config/zed/prompts .config/zed/themes .config/cmux/cmux.json \
     "Library/Application Support/Code/User/settings.json" \
     "Library/Application Support/Code/User/keybindings.json" \
     "Library/Application Support/Code/User/snippets" \
     "Library/Application Support/com.mitchellh.ghostty/config.ghostty" \
     .hireez-dev/skill
cp "$HOME/.zshrc" "$M/zshrc.old"
command -v code >/dev/null && code --list-extensions > "$M/vscode-extensions.txt"
brew bundle dump --file="$M/Brewfile.old-mac" --force >/dev/null 2>&1 || true

# Untracked .env files of the main clones under ~/Projects (not worktrees, not backups).
for repo in $HOME/Projects/*(/); do
  [[ -d $repo/.git ]] || continue
  git -C "$repo" ls-files --others --ignored --exclude-standard -- '.env*' '*/.env*' 2>/dev/null \
    | grep -v -E '(^|/)(node_modules|\.venv|\.claude)/|\.bak$' \
    | while read -r f; do
        ditto "$repo/$f" "$M/env/${repo:t}/$f"
        print -r -- "Projects/${repo:t}/$f" >> "$M/files.txt"
      done
done

find "$STAGE" \( -name __pycache__ -o -name .DS_Store -o -name lock.mdb \) -prune -exec rm -rf {} +
tar -czf "$OUT" -C "$STAGE" .
chmod 600 "$OUT"
echo "wrote $OUT ($(du -h "$OUT" | cut -f1), $(wc -l < "$M/files.txt" | tr -d ' ') files)"
echo "It contains API keys and env files. Move it by AirDrop or USB, and delete it after import."
