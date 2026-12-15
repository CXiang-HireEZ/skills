---
name: mac-setup
description: Set up a new Mac for Xiang's HireEZ work. Exports agent and app config from the old Mac, installs Homebrew, uv and nvm, then the Brewfile apps, then restores shell, git, AWS, CLAUDE.md, memory, skills, plugins, MCP servers, editor settings and repo env files. Use when the user runs /mac-setup or asks to set up, bootstrap, migrate to or provision a new computer or laptop, to export config from the old one, or to check what a machine is missing.
---

# Mac setup

Files in this skill's folder:

- `scripts/export.sh`: runs on the old Mac. Packs the config below into one archive, mode 600, on the Desktop.
- `scripts/bootstrap.sh`: Xcode command line tools, Homebrew, uv with Python, nvm with Node and the global npm packages.
- `Brewfile` and `Brewfile.personal`: the work and dev apps, and the personal and menu bar apps.
- `templates/zshrc.snippet`: the `~/.zshrc` block between `# >>> mac-setup >>>` and `# <<< mac-setup <<<`.
- `scripts/import.sh`: unpacks the archive into `$HOME` and `~/Projects`.
- `scripts/restore-agents.sh`: skills, Claude Code plugins and MCP servers.
- `scripts/verify.sh`: prints OK or MISSING for each tool, then what the Brewfile still lacks.

Every script checks before it changes something, so running it on a half-set-up Mac only fills the gaps. On a Mac that is not new, start with `scripts/verify.sh`.

## What the archive holds

| From the old Mac | Restored by |
|---|---|
| `~/.claude`: `CLAUDE.md`, `settings.json`, `keybindings.json`, `api-env.json` and the memory folders under `projects/` | import.sh |
| MCP servers from `~/.claude.json`, with their API key headers | restore-agents.sh |
| Plugin and marketplace lists, which skill is deployed to which agent | restore-agents.sh |
| `~/.codex`: `config.toml`, `AGENTS.md`, `rules/` | import.sh |
| `~/.agents` links (`AGENTS.md` points at `CLAUDE.md`) | import.sh |
| `~/.gitconfig`, `~/.aws/config`, `~/.npmrc`, the `HIREEZ_LLM_PROXY_API_KEY` line of `~/.zshrc` | import.sh |
| VS Code settings, keybindings, snippets and extension list; Zed and Ghostty settings | import.sh |
| Local skill sources in `~/.hireez-dev/skill` | import.sh |
| Untracked `.env*` files of the main clones in `~/Projects` | import.sh, once the repo is cloned |
| `brew bundle dump` of the old Mac, as `meta/Brewfile.old-mac` | step 2 compares it with the Brewfile |

Left out on purpose: sign-in tokens (`~/.codex/auth.json`, gh, acli, `~/.aws/credentials`), session history, caches, and the hooks and status line Orca writes into `settings.json`. Orca adds them again when it starts.

The skills themselves come from the GitHub repo `CXiang-HireEZ/skills`, which is the Skills Manager Git backup. That repo is public. The archive holds API keys and env files, so it never goes in that repo or any cloud folder. It moves by AirDrop or USB, and the user deletes it after setup.

## Starting on the new Mac

The skill is not on the new Mac yet. The user installs Claude Code with the native installer, then clones the skills repo over HTTPS, which needs no login:

```
git clone https://github.com/CXiang-HireEZ/skills.git ~/mac-setup-skills
```

Then the user asks Claude Code to follow `~/mac-setup-skills/mac-setup/SKILL.md`. Delete `~/mac-setup-skills` after step 7, because by then Skills Manager has its own copy.

## What only the user can do

Some steps need a password, a browser login or a GUI dialog. When one comes up, show the user the exact command, ask them to run it in their own terminal (in Claude Code, the `!` prefix), and wait until they say it is done:

- the Homebrew installer, which asks for the admin password;
- a cask whose `.pkg` installer asks for the password (zoom and google-drive often do);
- the Xcode command line tools dialog;
- opening the Skills Manager app once, so that it installs its CLI;
- `gh auth login`, `aws sso login`, `codex login`, and signing in to Bitwarden, Chrome, Orca and T3 Code;
- the OAuth prompts of the atlassian and ez-mcp MCP servers, the first time Claude Code uses them.

Never print the contents of the archive's key files, `api-env.json`, `mcp-servers.json` or env files. If a step fails, report the file name, not its contents.

## Steps

Run the steps in order. After each step, tell the user in one line what was done and what was skipped.

1. **Export from the old Mac.** Ask the user whether they still have the old Mac. If they do, they run `zsh scripts/export.sh` there and move the archive to the new Mac. If they don't, skip step 5. Step 7 then deploys every skill to Claude Code and skips plugins and MCP servers, which the user adds by hand at the end.

2. **Base tools.** Run `zsh scripts/bootstrap.sh`. Exit code 2 prints a `NEEDS_USER` line: hand it to the user, then run the script again. The script installs Node 18.12.1 as the nvm default, because native-agent-frontend, htm-backend, TM-Hiretual-Frontend and ez-a2ui pin it, plus Node 22 and 24. It installs Python 3.13 as the uv default, plus 3.12 and 3.14. Without a uv-managed 3.14, a repo that requires 3.14 or later gets brew's 3.15, which awscli pulls in, and packages such as `tiktoken` have no wheel for 3.15 yet.

3. **Brew apps.** Show the user the Brewfile sections and `Brewfile.personal`, and ask which personal apps they want. If the archive is there, extract `meta/Brewfile.old-mac` with `tar -xzf <archive> -C /tmp ./meta/Brewfile.old-mac` and list the formulae and casks it has that neither Brewfile has; ask the user which of those to add. Run `brew bundle --file=Brewfile`, and the personal file if they said yes. If `claude` already exists from the native installer, leave out the `claude-code@latest` line for this run, so two copies don't compete on PATH. Casks install to `~/Applications`: both Brewfiles set `cask_args appdir`, and step 2 puts `HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"` in `~/.zprofile` for later installs. Docker Desktop is the exception: its Brewfile line sets `/Applications`, where it was on the old Mac, so it can ask for the admin password. A cask that ships a `.pkg` installer (zoom, google-drive, dingtalk) ignores the app folder and asks for the admin password. The Brewfile starts redis as a brew service. When a cask fails on that prompt, finish the rest, then give the user the `brew install --cask --appdir=~/Applications <name>` commands.

4. **Shell.** Install oh-my-zsh without letting it replace `~/.zshrc`:
   `RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"`.
   Append `templates/zshrc.snippet` to `~/.zshrc`, unless the `# >>> mac-setup >>>` marker is already there. The snippet sets `JAVA_HOME` to brew's openjdk@17, because brew does not link openjdk@17 and `java` does not resolve without it. For the same reason it puts postgresql@16's `bin` on PATH for `psql`. Step 5 fills in the `__ASK_USER__` key; without an archive, ask the user to paste the key from Bitwarden into `~/.zshrc` themselves.

5. **Import config.** Run `zsh scripts/import.sh <archive>`. It moves an existing file that differs to `<file>.pre-import` before it copies; tell the user which `.pre-import` files it made. It installs the VS Code extensions from the old Mac. It unpacks the archive to `~/.mac-setup-import`, which step 7 reads.

6. **Git and GitHub.** `~/.gitconfig` came from the archive. Without the archive, set `user.name "Xiang Chen"`, `user.email xiangchen@hireez.com`, `rerere.enabled true` and `url."git@github.com:HireTeamMate/".insteadOf https://github.com/HireTeamMate/`. If `~/.ssh/id_ed25519` does not exist, run `ssh-keygen -t ed25519 -C xiangchen@hireez.com -f ~/.ssh/id_ed25519 -N ""`. Ask the user to run `gh auth login`, then run `gh ssh-key add ~/.ssh/id_ed25519.pub --title "<computer name>"` and check with `ssh -T git@github.com`.

7. **Skills, plugins and MCP servers.** Ask the user to open the Skills Manager app once. Then run `zsh scripts/restore-agents.sh`. It clones `CXiang-HireEZ/skills` into the Skills Manager library, deploys each skill to the agents it was on (Claude Code, Codex), installs the Claude Code plugins with their marketplaces, and adds the MCP servers at user scope. The `ez-aidlc` marketplace is the private repo `HireTeamMate/ez-aidlc-ops`, so this step needs step 6 done. A `failed:` line names what did not restore; a refused skill deploy means something already sits at that path, and Skills Manager left it untouched. Report it to the user instead of deleting it.

8. **AWS.** `~/.aws/config` came from the archive. Ask the user to run `aws sso login`. The default profile is `test2` in `us-west-2`. For login problems, use the `signing-in-to-aws` skill.

9. **Repos.** Ask before cloning. Clone into `~/Projects` with `gh repo clone HireTeamMate/<repo>`. The core set is `htm-backend`, `native-agent-backend`, `native-agent-frontend`, `TM-Hiretual-Frontend`, `TM-Hiretual-Backend-proxy`, `ez-profile-agent`, `ez-search-agent` and `databases`. Offer the other repos named in `~/.claude/CLAUDE.md`, and every repo listed as "waiting for a clone" by import.sh. Then run `zsh scripts/import.sh <archive>` again, which copies the env files into the new clones and never overwrites an existing one. The Node repos pull private `@hireteammate` packages from GitHub Packages. `~/.npmrc` points those scopes at `npm.pkg.github.com` and reads the token from `GITHUB_PACKAGES_TOKEN`, which the zshrc snippet sets from `gh auth token`. The gh login therefore needs the `read:packages` scope: ask the user to run `gh auth refresh -h github.com -s read:packages`. Without an archive, write that `~/.npmrc` (mode 600) yourself. For each Node repo, run `nvm install` and `npm ci`; for each uv repo, run `uv sync`. The `hireez-local-dev` and `hireez-devstack` skills cover starting the stack.

10. **Check and clean up.** Run `zsh scripts/verify.sh`. Give the user a table with one row per step and its result (done, skipped, or waiting for the user), then the MISSING lines and the user actions still open. Ask the user to delete the archive and `~/.mac-setup-import`, and on the old Mac the archive on the Desktop.

## Not installed by this skill

Tell the user about these at the end instead of looking for an installer:

- IT installs GlobalProtect, FortiEDR, FortiDLP and MacManage through device management.
- Google Docs, Sheets and Slides are Chrome apps; they come back when the user signs in to Chrome.
- `jira.app` was built with `pake-cli` (`npm i -g pake-cli`, then `pake https://hiretual.atlassian.net --name jira`).
- DevServers.app is built from `~/Projects/dev-servers-menubar`. Agent Orchestrator, EZ T3 Code, Markdown Preview and Grok Bot have no cask, so the user copies them from the old Mac or downloads them again.
- T3 Code, Orca and Obsidian keep their own settings; the user signs in to each and lets it sync.
