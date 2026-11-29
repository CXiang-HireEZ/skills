#!/bin/zsh
# Run on the NEW Mac after import.sh. Restores the skills library from GitHub, redeploys the
# skills to the agents they were on, installs the Claude Code plugins and adds the MCP servers.
# Exit code 2 means a step needs the user; the NEEDS_USER line says which.
set -uo pipefail

META=${MAC_SETUP_META:-$HOME/.mac-setup-import/meta}
SKILLS_REPO=git@github.com:CXiang-HireEZ/skills.git
SM=$HOME/.skills-manager/bin/skills-manager-cli
failed=()

# Skills library.
if [[ ! -x $SM ]]; then
  echo "NEEDS_USER: open the Skills Manager app once so it installs its CLI, then run this again." >&2
  exit 2
fi
if [[ $("$SM" --json git status | jq -r .is_repo) != true ]]; then
  "$SM" git clone "$SKILLS_REPO" || { echo "skills clone failed; check: ssh -T git@github.com" >&2; exit 1; }
fi
# One skill per call: a refused target fails only that skill. Skills Manager leaves it untouched.
if [[ -s $META/skill-deployments.json ]]; then
  pairs=($(jq -r '.[] | .id as $i | .name as $n | .deployed_to[] | "\(.)|\($i)|\($n)"' "$META/skill-deployments.json"))
else
  pairs=($("$SM" --json skills list | jq -r '.[] | "claude_code|\(.id)|\(.name)"'))
fi
for pair in $pairs; do
  agent=${pair%%|*}; rest=${pair#*|}; id=${rest%%|*}; name=${rest#*|}
  "$SM" skills deploy "$id" --agent "$agent" >/dev/null || failed+="skill $name on $agent"
done

# Claude Code plugins. Each install adds its marketplace if it is missing.
if [[ -s $META/plugins.json ]]; then
  have=$(claude plugin list 2>/dev/null)
  for p in $(jq -r '.plugins[]' "$META/plugins.json"); do
    print -r -- "$have" | grep -qF "$p" && continue
    repo=$(jq -r --arg m "${p#*@}" '.marketplaces[$m] // empty' "$META/plugins.json")
    if [[ -n $repo ]]; then
      claude plugin install "${p%@*}" --marketplace "$repo" || failed+="plugin $p"
    else
      claude plugin install "$p" || failed+="plugin $p"
    fi
  done
fi

# MCP servers, at user scope. The JSON goes through stdin so keys stay out of the process list.
if [[ -s $META/mcp-servers.json ]]; then
  for name in $(jq -r 'keys[]' "$META/mcp-servers.json"); do
    jq -e --arg n "$name" '.mcpServers[$n]' ~/.claude.json >/dev/null 2>&1 && continue
    jq -c --arg n "$name" '.[$n]' "$META/mcp-servers.json" \
      | claude mcp add-json -s user "$name" - >/dev/null || failed+="mcp $name"
  done
fi

if (( ${#failed} )); then
  echo "failed: ${(j:, :)failed}"
  exit 1
fi
echo "skills, plugins and MCP servers restored"
