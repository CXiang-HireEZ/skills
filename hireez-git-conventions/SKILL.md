---
name: hireez-git-conventions
description: HireEZ git conventions for commit messages, branch names, and PR targets. Use when committing, creating or naming a branch, or opening a PR in any HireTeamMate (hireEZ) repo. `databases` and `native-agent-k8s-common-job` have their own branch flow, described in the skill.
---

# HireEZ git conventions

Applies to all hireEZ repos (HireTeamMate org), for example `TM-Hiretual-Frontend`, `htm-backend`, `native-agent-frontend`, `native-agent-backend` and the `ez-*-agent` repos.

`databases` and `native-agent-k8s-common-job` use a different branch flow. The commit message rules below still apply there. Do not use the release-tag workflow or `scripts/create_dev_pr.py` in those repos. Use this flow:

- **`native-agent-k8s-common-job`:** cut `xiangchen/<TICKET>` from `origin/master` and open the PR into `master`.
- **`databases`:** this repo has the long-lived branches `master`, `release` and `develop`. The `release` branch feeds the staging environment. The `develop` branch feeds the dev environment.
  1. Cut `xiangchen/from-master/<TICKET>` from `origin/master`. Make all changes on this branch, follow-up fixes too. Open the PR into `master`.
  2. For dev and staging, open PRs from the same from-master branch into `develop` and into `release`. Do not cherry-pick.
  3. Only if the PR into `develop` or `release` has conflicts: cut `xiangchen/from-develop/<TICKET>` from `origin/develop` (or `xiangchen/from-release/<TICKET>` from `origin/release`), merge the from-master branch into it, resolve the conflicts there and open the PR from it. Do not write code on this branch. After a follow-up fix, merge the from-master branch into it again.
  4. Before you open the `develop` or `release` PR, check its diff. A merge also brings the `master` commits that the target branch does not have yet. The diff must show only the changes of this ticket.

## Commit messages

```
<TICKET> <Imperative description> [ez-ai-assisted]
```

- Ticket first, then a space. No colon, no `feat:`/`fix:` prefix. Ticket is a Jira key, almost always `HT5-xxxxx`.
- Imperative, plain-English sentence describing the behavior change, e.g. `HT5-45806 Let the candidate sign with any name they type`.
- Append `[ez-ai-assisted]` when AI helped significantly.
- Test-only commits: `<TICKET> [fix-ut]<description>`, e.g. `HT5-45930 [fix-ut]Check the offer approval is among the personal cards`.
- Merge commits also lead with the ticket: `HT5-45806 Merge erbing/HT5-45806 into the 10/18 hotfix`.

Documented in `native-agent-backend/AGENTS.md` and `native-agent-backend/docs/legacy/claude-guide.md`.

## Long-lived branches

- `master`: default / production.
- `develop`: integration.
- `hotfix/MMDDYYYY`: dated hotfix branch (e.g. `hotfix/10182026`), PR'd into `master`.
- `release/*`, `common/*`: also valid PR targets per CI.
- Releases are tags, not branches: `release/MMDDYYYY`, then `.1`, `.2`, … for follow-ups.

## Workflow for bug fixes and feature changes (Xiang's convention)

Follow this for every bug fix or feature modification.

1. **Branch from the latest release tag.** Fetch tags and cut the work branch from the newest `release/*` tag:
   ```bash
   git fetch origin --tags
   TAG=$(git tag -l 'release/*' --sort=-creatordate | head -1)
   git checkout -b xiangchen/<TICKET>[/<short-description>] "$TAG"
   ```
2. **Name the branch** `xiangchen/<TICKET>/<optional-short-description>`, e.g. `xiangchen/HT5-46102` or `xiangchen/HT5-46102/fix-offer-signature`. This is the "from-release" branch. It is the only long-lived branch of the ticket.
3. **All changes go on the from-release branch.** This includes the first change, every follow-up fix, and every bug that QA finds on dev or on stage. Never write code on a temporary `from-develop` branch: a temporary branch only carries cherry-picks and conflict resolutions. A change made only on a temporary branch never reaches `master`, so it is lost on stage.
4. **Bring the branch into `develop` with `scripts/create_dev_pr.py`.** Run it each time that the from-release branch has new commits to test on dev:
   ```bash
   python3 ~/.claude/skills/hireez-git-conventions/scripts/create_dev_pr.py [--repo DIR] [--dry-run] [BRANCH]
   ```
   - It pushes the from-release branch and checks with `git merge-tree` if the branch merges into `origin/develop` without conflicts.
   - No conflicts: it opens the PR from the from-release branch into `develop`.
   - Conflicts: it makes a temporary branch `xiangchen/from-develop/<TICKET>-<N>` from `origin/develop` in a separate worktree (`<repo>.to-dev.<TICKET>-<N>`). It cherry-picks (`-x`) only the commits since the release tag that `develop` does not have yet, pushes the temporary branch and opens the PR from it. `<N>` is the next free number.
   - If a cherry-pick stops on a conflict, go to that worktree, resolve the conflict only, run `git cherry-pick --continue`, then run the script again with `--finish`.
   - After the PR is merged, delete the temporary branch and remove its worktree. The next round of fixes gets a new temporary branch.
   - After the weekly reset of `develop`, run the script again if the ticket is not in `master` yet. It picks again all the commits that the new `develop` does not have.
   - Turn on `git config --global rerere.enabled true`, so that git reuses a conflict resolution that you made before.
5. **Ship to production.** Once the change is tested and approved, PR the from-release branch into `master` (the production branch). Never PR a temporary `from-develop` branch into `master`.
   - **Never do this step on your own.** Don't open or merge the `master` PR as part of finishing a task. Only do it when Xiang explicitly says to.
6. **Subtasks and follow-up bug tickets reuse the original branch.** A ticket may have subtasks for related bugs or tasks. QA may also file a separate bug ticket about a change from an earlier ticket. That bug ticket is often not a subtask of the earlier ticket and may have no Jira link to it at all, so don't rely on Jira links to spot it. Read the bug and check whether it is about code an earlier ticket of yours changed. Either way, the fix usually depends on the earlier ticket's code, which may not be in a release tag or in `develop` yet. Don't cut a new branch from the release tag or from `develop`. Commit on the earlier ticket's from-release branch, and bring it into `develop` with the script as in step 4.
   - **Start each commit message with the ORIGINAL ticket's number, not the new bug ticket's.** Put the bug ticket in the body as `Also for <BUG-TICKET>.` The release type is set on the original ticket only, so every commit on the branch must lead with it. Example on `xiangchen/HT5-46102`:
     ```
     HT5-46102 Keep the signature field when the offer is re-sent [ez-ai-assisted]

     Also for HT5-46230.
     ```
   - The same applies to every follow-up fix on that branch: subtasks, QA bug tickets, and fixes that a later ticket adds to the same work.
   - The PR title and description can still list the bug tickets, so reviewers and Jira see them.
7. **A new feature that depends on a feature that is only in `develop`.** Example: HT5-2 needs the code of HT5-1, and HT5-1 is in `develop` but not in `master` yet.
   - Never cut the branch from `develop`. `develop` has changes of other people that are not released, and some never will be. A branch from `develop` brings all of them into `master`.
   - Cut the branch from the from-release branch of the dependency:
     ```bash
     git fetch origin
     git switch -c xiangchen/HT5-2 origin/<owner>/HT5-1
     ```
   - To test on dev, run `scripts/create_dev_pr.py` as in step 4. The script skips the HT5-1 commits that `develop` already has and picks only the HT5-2 commits.
   - You can open the `master` PR early with the HT5-1 branch as its base. The diff then shows only the HT5-2 changes, so the review can start. When HT5-1 is merged into `master` and its branch is deleted, GitHub changes the base of the PR to `master`.
   - Do not merge HT5-2 into `master` before HT5-1. If you do, HT5-1 goes to `master` with it.
   - When HT5-1 is in `master`, HT5-2 can go into `master` in the same week. A new release tag is not necessary. Rebase is not necessary, because the HT5-1 commits are already in `master`.
   - Exception: if HT5-1 was squash-merged into `master`, the commits in `master` have other hashes. Then the HT5-2 PR also shows the HT5-1 changes. Move the branch first:
     ```bash
     git rebase --onto origin/master origin/<owner>/HT5-1 xiangchen/HT5-2
     ```
   - If the HT5-1 owner adds commits later, merge their branch into yours. If they rewrite the history (rebase or squash), use `git rebase --onto <their new branch> <old base commit> xiangchen/HT5-2`.
   - A branch cut from `develop` is allowed only for an experiment that only runs on dev and is never released. Never open a `master` PR from such a branch.

## Other branch names seen in the repos

Documented format: `username/from-branch/TICKET-ID` (e.g. `alice/from-dev/IM-10481`). Teammates also use `username/TICKET`, `username/from-hotfix/TICKET`, `from-hotfix/TICKET`, and `username/develop/TICKET-short-suffix`. Use the workflow above for your own branches.

## Hooks and CI

- `TM-Hiretual-Frontend`, `native-agent-frontend`: pre-commit runs lint-staged + `ts-check`.
- `htm-backend`: pre-commit is off unless `HTM_PRECOMMIT=1` or `git config htm.precommit.enabled true`; pre-push always runs lint-staged + full build.
- No commitlint and no PR templates; the format is not enforced automatically.
- PR CI runs on PRs into `develop`, `master`, `release/*`, `hotfix/*`.
