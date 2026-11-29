---
name: mac-setup
description: Set up a new Mac for Xiang's HireEZ work. Installs Homebrew, uv and nvm first, then the apps and CLIs in the Brewfile, then shell, git, SSH, AWS, Java, repos and agent config. Use when the user runs /mac-setup or asks to set up, bootstrap or provision a new computer or laptop, or to check what a machine is missing.
---

# Mac setup

Files in this skill's folder:

- `scripts/bootstrap.sh`: phase 1. Xcode command line tools, Homebrew, uv with Python, nvm with Node and the global npm packages.
- `Brewfile`: the work and dev apps and CLIs.
- `Brewfile.personal`: menu bar and personal apps.
- `templates/zshrc.snippet`: the `~/.zshrc` block, between `# >>> mac-setup >>>` and `# <<< mac-setup <<<`.
- `scripts/verify.sh`: prints OK or MISSING for each tool, then what the Brewfile still lacks.

Every step checks before it installs, so running the skill on a half-set-up Mac only fills the gaps. Start with `scripts/verify.sh` when the Mac is not new.

## What only the user can do

Some steps need a password, a browser login or a GUI dialog. The agent cannot complete them. When one comes up, show the user the exact command, ask them to run it in their own terminal (in Claude Code, the `!` prefix), and wait for them to say it is done:

- the Homebrew installer, which asks for the admin password;
- a cask whose `.pkg` installer asks for the password (zoom, google-drive and okta-verify often do);
- `gh auth login`, `aws sso login`, and signing in to Bitwarden, Okta Verify, Slack, Chrome and the agent apps;
- the Xcode command line tools dialog.

Secrets never go in this skill or in a command line the agent runs. `HIREEZ_LLM_PROXY_API_KEY` is in Bitwarden: ask the user to paste it into `~/.zshrc` themselves, or to give it through a secret prompt if the host has one.

## Steps

Run the steps in order. After each step, tell the user in one line what was installed and what was skipped.

1. **Base tools.** Run `zsh scripts/bootstrap.sh`. Exit code 2 prints a `NEEDS_USER` line: hand that to the user as described above, then run the script again. It installs Node 18.12.1 as the nvm default, because native-agent-frontend, htm-backend, TM-Hiretual-Frontend and ez-a2ui pin it, plus Node 22 and 24. It installs Python 3.13 as the uv default, plus 3.12.

2. **Brew apps.** Show the user the Brewfile sections and `Brewfile.personal`, and ask which personal apps they want. Then run `brew bundle --file=Brewfile`, and the personal file if they said yes. If `claude` already exists because Claude Code was installed with the native installer, remove the `claude-code@latest` line for this run, so two copies don't compete on PATH. When a cask fails on a password prompt, finish the rest, then give the user the list of `brew install --cask <name>` commands to run.

3. **Shell.** Install oh-my-zsh without letting it replace `~/.zshrc`:
   `RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"`.
   Then append `templates/zshrc.snippet` to `~/.zshrc`, unless the `# >>> mac-setup >>>` marker is already there. Leave the `__ASK_USER__` placeholder for the user to replace. The snippet sets `JAVA_HOME` to brew's openjdk@17. Without it, `java` does not resolve, because brew does not link openjdk@17.

4. **Git and GitHub.** Set:
   ```
   git config --global user.name "Xiang Chen"
   git config --global user.email xiangchen@hireez.com
   git config --global rerere.enabled true
   git config --global url."git@github.com:HireTeamMate/".insteadOf https://github.com/HireTeamMate/
   ```
   If `~/.ssh/id_ed25519` does not exist, run `ssh-keygen -t ed25519 -C xiangchen@hireez.com -f ~/.ssh/id_ed25519 -N ""`. Ask the user to run `gh auth login`, then run `gh ssh-key add ~/.ssh/id_ed25519.pub --title "<computer name>"` and check access with `ssh -T git@github.com`.

5. **AWS.** Ask the user to copy `~/.aws/config` from the old Mac, or to set up the SSO profiles with `aws configure sso`. Never copy `~/.aws/credentials`. The default profile is `test2` in `us-west-2`. For login problems, use the `signing-in-to-aws` skill.

6. **Repos.** Ask before cloning. Clone into `~/Projects` with `gh repo clone HireTeamMate/<repo>`. The core set is `htm-backend`, `native-agent-backend`, `native-agent-frontend`, `TM-Hiretual-Frontend`, `TM-Hiretual-Backend-proxy`, `ez-profile-agent`, `ez-search-agent` and `databases`. Offer the other repos named in `~/.claude/CLAUDE.md`. For each Node repo, run `nvm install` and `npm ci`. For each uv repo, run `uv sync`. Env files (`.env`, `.env.local`) are not in git: ask the user to copy them from the old Mac. The `hireez-local-dev` skill covers starting the stack.

7. **Agents.** Open the Skills Manager app, restore the library from its Git backup, and deploy the skills to Claude Code. The skills include `hireez-devstack`, which links `devstack` into `~/.local/bin`. Ask the user to copy `~/.claude/CLAUDE.md`, `~/.claude/settings.json` and `~/.codex/config.toml` from the old Mac. MCP servers hold their own API keys, so the user adds them again with `claude mcp add`. The servers in use are atlassian, aws-mcp, chrome-devtools, devops-ai, ez-mcp, helper-prod2, helper-test2 and the logfire plugin.

8. **VS Code extensions.** Run `code --install-extension <id>` for each of:
   `anthropic.claude-code`, `esbenp.prettier-vscode`, `mrmlnc.vscode-scss`, `ms-python.python`, `ms-python.vscode-pylance`, `ms-python.debugpy`, `ms-python.vscode-python-envs`, `tamasfe.even-better-toml`.

9. **Check.** Run `zsh scripts/verify.sh`. Give the user a table with one row per step and its result (done, skipped, or waiting for the user), followed by the MISSING lines and the user actions still open.

## Not installed by this skill

Tell the user about these at the end instead of looking for an installer:

- IT installs GlobalProtect, FortiEDR, FortiDLP and MacManage through device management.
- Google Docs, Sheets and Slides are Chrome apps; they come back when the user signs in to Chrome.
- `jira.app` was built with `pake-cli` (`npm i -g pake-cli`, then `pake https://hiretual.atlassian.net --name jira`).
- DevServers.app is built from `~/Projects/dev-servers-menubar`. Agent Orchestrator, EZ T3 Code, Markdown Preview and Grok Bot have no cask, so the user copies them from the old Mac or downloads them again.
