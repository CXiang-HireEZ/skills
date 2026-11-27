#!/usr/bin/env python3
"""Open the PR that brings a ticket branch into develop.

Usage:
  create_dev_pr.py [--repo DIR] [--base develop] [--dry-run] [BRANCH]
  create_dev_pr.py --finish        (run inside the temporary worktree)

1. Push BRANCH (default: the current branch) to origin.
2. Check if BRANCH merges into origin/<base> without conflicts (git merge-tree).
3. No conflicts: open a PR from BRANCH into <base>.
4. Conflicts: make a temporary branch <user>/from-develop/<TICKET>-<N> from
   origin/<base> in a separate worktree, cherry-pick (-x) the commits of BRANCH
   that are not on <base> yet, push it and open the PR from it.
   If a cherry-pick stops on a conflict, resolve the conflict in that worktree,
   run `git cherry-pick --continue`, then run this script with --finish.

The temporary branch only carries cherry-picks and conflict resolutions.
All code changes go on BRANCH.
"""
import argparse
import os
import re
import subprocess
import sys

TEMP_MARK = "/from-develop/"
TICKET_RE = re.compile(r"[A-Z][A-Z0-9]+-\d+")


def git(*args, repo=None, check=True):
    cmd = ["git"] + (["-C", repo] if repo else []) + list(args)
    r = subprocess.run(cmd, capture_output=True, text=True)
    if check and r.returncode != 0:
        sys.exit(f"git {' '.join(args)} failed:\n{r.stderr.strip()}")
    return r


def out(*args, repo=None):
    return git(*args, repo=repo).stdout.strip()


def run(cmd, dry):
    print("+ " + " ".join(cmd))
    if dry:
        return ""
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(r.stderr.strip())
    return r.stdout.strip()


def existing_pr(repo, head, base):
    r = subprocess.run(
        ["gh", "pr", "list", "--head", head, "--base", base, "--state", "open",
         "--json", "url", "--jq", ".[0].url"],
        cwd=repo, capture_output=True, text=True)
    return r.stdout.strip()


def open_pr(repo, head, base, title, body, dry):
    url = existing_pr(repo, head, base)
    if url:
        print(f"An open PR from {head} into {base} exists already: {url}")
        return
    run(["git", "-C", repo, "push", "-u", "origin", head], dry)
    cmd = ["gh", "pr", "create", "--base", base, "--head", head,
           "--title", title, "--body", body]
    print("+ gh pr create --base", base, "--head", head, "--title", repr(title))
    if not dry:
        r = subprocess.run(cmd, cwd=repo, capture_output=True, text=True)
        if r.returncode != 0:
            sys.exit(r.stderr.strip())
        print(r.stdout.strip())


def ticket_of(branch):
    m = TICKET_RE.search(branch)
    if not m:
        sys.exit(f"No ticket ID in branch name {branch}")
    return m.group(0)


def missing_commits(repo, branch, base_ref):
    """Commits of branch since its release tag that base_ref does not have yet."""
    tag = git("describe", "--tags", "--abbrev=0", "--match", "release/*", branch,
              repo=repo, check=False).stdout.strip()
    args = ["cherry", base_ref, branch] + ([tag] if tag else [])
    lines = out(*args, repo=repo).splitlines()
    shas = [l[2:] for l in lines if l.startswith("+ ")]
    # git cherry also lists merge commits; skip them.
    return [s for s in shas if len(out("rev-list", "--parents", "-n1", s, repo=repo).split()) == 2], tag


def next_temp_name(repo, branch, ticket):
    user = branch.split("/")[0]
    local = out("branch", "--list", "--format=%(refname:short)", repo=repo).splitlines()
    remote = [l.split("refs/heads/")[-1] for l in
              out("ls-remote", "--heads", "origin", repo=repo).splitlines()]
    taken = set(local) | set(remote)
    n = 1
    while f"{user}{TEMP_MARK}{ticket}-{n}" in taken:
        n += 1
    return f"{user}{TEMP_MARK}{ticket}-{n}"


def pr_text(repo, source, commits, base, temp):
    subjects = [out("log", "-1", "--format=%s", c, repo=repo) for c in commits]
    title = subjects[-1] if subjects else source
    lines = [f"Brings `{source}` into `{base}`."]
    if temp:
        lines.append(f"\nTemporary branch: it only carries cherry-picks of `{source}` and "
                     "conflict resolutions. Delete it after the merge. "
                     f"Make all code changes on `{source}`.")
    if subjects:
        lines.append("\nCommits:")
        lines += [f"- {c[:10]} {s}" for c, s in zip(commits, subjects)]
    return title, "\n".join(lines)


def finish(dry):
    repo = out("rev-parse", "--show-toplevel")
    temp = out("rev-parse", "--abbrev-ref", "HEAD")
    if TEMP_MARK not in temp:
        sys.exit(f"--finish must run in the temporary worktree; current branch is {temp}")
    gitdir = out("rev-parse", "--git-dir")
    if os.path.exists(os.path.join(gitdir, "CHERRY_PICK_HEAD")):
        sys.exit("A cherry-pick is still in progress. Resolve it and run "
                 "`git cherry-pick --continue` first.")
    source = git("config", f"branch.{temp}.toDevSource", check=False).stdout.strip()
    base = git("config", f"branch.{temp}.toDevBase", check=False).stdout.strip() or "develop"
    if not source:
        sys.exit(f"No source branch recorded for {temp}")
    pending = git("config", "--get-all", f"branch.{temp}.toDevPending", check=False).stdout.split()
    if pending:
        cherry_pick(repo, pending, temp)
    commits = out("rev-list", "--reverse", f"origin/{base}..HEAD").splitlines()
    title, body = pr_text(repo, source, commits, base, temp=True)
    open_pr(repo, temp, base, title, body, dry)
    print(f"\nWhen the PR is merged, remove the worktree: git worktree remove {repo}")


def cherry_pick(worktree, shas, temp):
    for i, sha in enumerate(shas):
        r = git("cherry-pick", "-x", sha, repo=worktree, check=False)
        if r.returncode != 0:
            rest = shas[i + 1:]
            git("config", "--unset-all", f"branch.{temp}.toDevPending", repo=worktree, check=False)
            for s in rest:
                git("config", "--add", f"branch.{temp}.toDevPending", s, repo=worktree)
            sys.exit(
                f"\nCherry-pick of {sha[:10]} stopped on a conflict in {worktree}.\n"
                f"1. cd {worktree}\n"
                "2. Resolve the conflict only. Do not make other changes here.\n"
                "3. git add <files> && git cherry-pick --continue\n"
                f"4. python3 {os.path.abspath(__file__)} --finish")
    git("config", "--unset-all", f"branch.{temp}.toDevPending", repo=worktree, check=False)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("branch", nargs="?")
    p.add_argument("--repo", default=".")
    p.add_argument("--base", default="develop")
    p.add_argument("--finish", action="store_true")
    p.add_argument("--dry-run", action="store_true", help="check and print, but do not push, branch or open a PR")
    a = p.parse_args()
    if a.finish:
        return finish(a.dry_run)

    repo = out("rev-parse", "--show-toplevel", repo=a.repo)
    branch = a.branch or out("rev-parse", "--abbrev-ref", "HEAD", repo=repo)
    if TEMP_MARK in branch:
        sys.exit(f"{branch} is a temporary branch. Run this script on the ticket branch.")
    ticket = ticket_of(branch)
    git("fetch", "origin", a.base, "--tags", repo=repo)
    base_ref = f"origin/{a.base}"

    clean = git("merge-tree", "--write-tree", "--quiet", base_ref, branch,
                repo=repo, check=False).returncode == 0
    commits, tag = missing_commits(repo, branch, base_ref)
    if not commits:
        print(f"{base_ref} has all commits of {branch} since {tag or 'its base'}. Nothing to do.")
        return
    print(f"{len(commits)} commit(s) of {branch} since {tag or 'its base'} are not on {base_ref}.")

    if clean:
        print(f"{branch} merges into {base_ref} without conflicts.")
        title, body = pr_text(repo, branch, commits, a.base, temp=False)
        return open_pr(repo, branch, a.base, title, body, a.dry_run)

    temp = next_temp_name(repo, branch, ticket)
    worktree = os.path.join(os.path.dirname(repo),
                            f"{os.path.basename(repo)}.to-dev.{temp.split('/')[-1]}")
    print(f"{branch} has conflicts with {base_ref}. Using temporary branch {temp} in {worktree}.")
    if a.dry_run:
        for c in commits:
            print(f"  would cherry-pick {out('log', '-1', '--format=%h %s', c, repo=repo)}")
        return
    git("worktree", "add", "-b", temp, worktree, base_ref, repo=repo)
    git("config", f"branch.{temp}.toDevSource", branch, repo=repo)
    git("config", f"branch.{temp}.toDevBase", a.base, repo=repo)
    cherry_pick(worktree, commits, temp)
    title, body = pr_text(repo, branch, commits, a.base, temp=True)
    open_pr(worktree, temp, a.base, title, body, False)
    print(f"\nWhen the PR is merged, remove the worktree: git worktree remove {worktree}")


if __name__ == "__main__":
    main()
