---
name: hireez-ticket-workspace
description: Set up a ticket workspace at ~/Projects/workspace/<TICKET> for a HireEZ Jira ticket. Finds the repos the ticket involves, puts a git worktree of each ticket branch in the ticket folder, copies the local env files from the main clones, installs dependencies (uv sync, npm ci) and copies the ticket documents. Use when the user runs /hireez-ticket-workspace, or asks to set up, create or refresh a workspace or worktrees for a ticket.
argument-hint: <TICKET> [repo,repo...]
---

# HireEZ ticket workspace

A ticket workspace is `~/Projects/workspace/<TICKET>/`. It holds one git worktree for each branch of the ticket, plus `docs/`. The layout and the folder names are described in `~/Projects/workspace/AGENTS.md`. Read that file first if you have not read it in this session.

The script `scripts/ticket-workspace` in this skill folder does the mechanical work. It is safe to run again: it skips worktrees and env files that are already in place.

## Steps

1. **Get the ticket key.** It is the first argument, for example `HT5-47938`. If there is no argument, use the ticket key in the current git branch. If you cannot find a key, ask the user.

2. **Find the repos.** Run a dry run with fetch:

   ```bash
   ~/.claude/skills/hireez-ticket-workspace/scripts/ticket-workspace <TICKET> --fetch --dry-run
   ```

   The script finds each main clone in `~/Projects` that has a local or `origin` branch named `<user>/<TICKET>` or `<user>/from-<base>/<TICKET>`.

   Then look for repos that the ticket needs but that have no branch yet:
   - Read the ticket with `acli jira workitem view <TICKET>` (and the parent Story, if there is one).
   - Read the spec and plan in `~/Projects/*/.ez-ai/sessions/<TICKET>/` and in the sessions folder of the parent Story, if they exist.
   - Use the repo list in `~/.claude/CLAUDE.md` to map service names (htm, NAB, FE, PA) to repo folders.

   If a needed repo has no branch, ask the user for the base line (master or develop). Then pass the repo in `--repos` with `--new <base>`.

3. **Show the plan.** Tell the user which worktrees the dry run will add or move, and which it will skip, with the reason for each skip. Ask before you continue if the plan moves worktrees that other threads or the devstack may use. Otherwise continue.

4. **Run it.**

   ```bash
   ~/.claude/skills/hireez-ticket-workspace/scripts/ticket-workspace <TICKET> [--repos a,b] [--new develop] [--topics]
   ```

   - `--topics` also sets up topic branches (`<user>/from-develop/<TICKET>-<topic>`). Use it only if the user asks for them.
   - `--no-deps` and `--no-env` skip the install and the env copy.
   - The installs run 4 at a time, and each one writes a log to `<TICKET>/.setup-logs/<folder>.log`. `npm ci` can take several minutes. Run the command in the background if your harness allows it.

5. **Fix what the script skipped.** These cases need a decision. Do not force them:
   - `checked out in the main clone`: git lets one branch be in only one worktree. Tell the user. Do not switch the main clone yourself, because it can have local-only edits (for example a `skip-worktree` file).
   - `uncommitted changes` or `a running process uses`: the old worktree is in use. Tell the user the path.
   - A `FAILED` install: read the log, fix the cause (often the wrong Python or Node version), and run the script again.

6. **Copy the ticket documents.** The script copies `~/Projects/*/.ez-ai/sessions/<TICKET>/` into `<TICKET>/docs/`. A Story sessions folder (for example `HT5-47936`) often also holds the documents of its sub-tasks and of other tickets. Copy only the files for this ticket into `docs/`. Check the ticket key in the title or the first lines of each file. Put files for one repo only in `docs/per-repo/`.

7. **Report.** Give the workspace path and a table with one row for each folder: the branch, the worktree result (added, moved, exists or skipped and why), the env files copied and the install result. List what the user must do by hand.

## What the script does

- **Folder names:** `<repo>` for `<user>/<TICKET>` and `<user>/from-master/<TICKET>`, `<repo>--develop` for `from-develop`, `<repo>--release` for `from-release`, and `<repo>--<base>-<topic>` for topic branches. If two branches map to one folder, the script keeps the newer branch and prints a note.
- **Worktrees:** a branch that is not checked out gets `git worktree add`. A branch that is in another linked worktree gets `git worktree move`, but only if that worktree is clean and no process runs in it. A branch that exists only on `origin` gets a local tracking branch.
- **Env files:** the script copies ignored local files from the main clone `~/Projects/<repo>`: `.env`, `.env.development`, `.env.local`, `vite.*local.config.ts` and `public/env.js`. If the main clone has `.env.devstack-backup`, the script copies that file instead, because devstack edits `.env` in place. The script never overwrites a file that already exists in the worktree.
- **Dependencies:** each worktree gets its own `.venv` or `node_modules`. The script does not link them to the main clone. The reason: a uv `.venv` installs the project as editable, so a shared one runs the main clone's code. Also, the lockfile can differ between branches. The uv and npm caches keep the installs fast.
  - Python: `uv sync --all-groups --python <version>`. The version is from `.python-version`, else the main clone's `.venv`, else 3.13. Without a pinned version, uv can pick a Python version that has no wheels for some packages.
  - Node: `npm ci` with the Node version from `.nvmrc` or `engines.node`, through nvm.
- **Workspace root:** if `~/Projects/workspace/AGENTS.md` or `CLAUDE.md` is missing, the script writes them from `templates/`.

## Related skills

- `hireez-devstack` runs the local stack. `devstack up ... --ticket <TICKET>` finds the worktrees in the workspace, because their paths contain the ticket key.
- `hireez-git-conventions` has the branch and commit rules.
