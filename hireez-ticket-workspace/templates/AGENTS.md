# Ticket workspaces

This folder keeps one folder for each Jira ticket. Each ticket folder holds the git worktrees of all repos that the ticket changes. Thus, all code for one ticket is in one place.

## Structure

```
~/Projects/workspace/
├── AGENTS.md                      # this file
├── CLAUDE.md                      # imports this file for Claude Code
└── <TICKET>/                      # for example HT5-47938
    ├── docs/                      # spec, plan, elaboration, progress, handoff, contracts, diagrams
    ├── <repo>/                    # worktree of the master-line branch
    ├── <repo>--develop/           # worktree of the develop-line branch
    ├── <repo>--release/           # worktree of the release-line branch (only if needed)
    └── <repo>--develop-<topic>/   # worktree of a topic branch (only if needed)
```

- The ticket folder name is the Jira key, for example `HT5-47938`. If the ticket is a sub-task, use the key of the sub-task that the branches use.
- Each repo folder is a linked git worktree of the main clone `~/Projects/<repo>`. It is not a separate clone. The main clone keeps the shared objects, remotes and hooks.
- Each worktree folder has exactly one branch. The folder name tells which base line the branch goes to:

| Branch | Folder |
| --- | --- |
| `xiangchen/<TICKET>` or `xiangchen/from-master/<TICKET>` | `<repo>` |
| `xiangchen/from-develop/<TICKET>` | `<repo>--develop` |
| `xiangchen/from-release/<TICKET>` | `<repo>--release` |
| `xiangchen/from-develop/<TICKET>-<topic>` | `<repo>--develop-<topic>` |

## Ticket documents

`<TICKET>/docs/` keeps the working documents of the ticket: the spec, the plan, the elaboration, the progress log, the handoff, the contracts between repos and the diagrams. These documents are not in a git repo. Put documents for one repo only in `docs/per-repo/`, with the repo name in the file name, for example `spec-htm-backend.md`. Put documents of another ticket in the folder of that ticket.

## Rules

- Make each change in the worktree whose branch it belongs to. Do not switch the branch of a worktree to another ticket. Make a new worktree in the other ticket folder.
- Git does not let two worktrees use the same branch. If a branch is already checked out somewhere else, move that worktree into the ticket folder with `git worktree move`. Do not use `git worktree add --force`.
- A change goes to the develop line by cherry-pick from the master-line branch, never by merge.
- The main clones in `~/Projects/<repo>` stay on their default branch when possible. Do not do ticket work in a main clone.
- Each worktree needs its own dependencies (`uv sync`, `npm install`) and its own local config files (`.env`, `.env.local`). Git does not copy files that it ignores.
- Before you delete a ticket folder, check each worktree for changes that are not committed or not pushed. Then remove each worktree with `git -C ~/Projects/<repo> worktree remove <path>`. Do not use `rm -rf`, because it leaves stale worktree records in the main clone.

## Add a worktree

Run these commands from the main clone. Replace the values in angle brackets.

```sh
cd ~/Projects/<repo>
git fetch origin
# The branch exists on the remote:
git worktree add ~/Projects/workspace/<TICKET>/<folder> <branch>
# The branch is new:
git worktree add -b <branch> ~/Projects/workspace/<TICKET>/<folder> origin/<base>
# The branch is checked out in another worktree:
git worktree move <old path> ~/Projects/workspace/<TICKET>/<folder>
```

To see all worktrees of a repo: `git -C ~/Projects/<repo> worktree list`.
