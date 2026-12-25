"""Checks how the Herdr projects sidebar decides which worktree an agent works in."""

import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "home/dot_config/herdr-app/mods/worktree-side"))
import resolve as r  # noqa: E402


def git(cwd, *args):
    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", *args], cwd=cwd, check=True, capture_output=True)


def codex(raw):
    return {"type": "response_item", "payload": {"type": "custom_tool_call", "input": raw}}


def claude(**given):
    return {"type": "assistant", "message": {"content": [{"type": "tool_use", "input": given}]}}


os.makedirs(os.path.join(ROOT, "tmp"), exist_ok=True)
with tempfile.TemporaryDirectory(dir=os.path.join(ROOT, "tmp")) as tmp:
    main = os.path.join(os.path.realpath(tmp), "repo")
    os.mkdir(main)
    git(main, "init", "-q", "-b", "develop")
    git(main, "commit", "-qsm", "test: one", "--allow-empty")
    a, ab = f"{main}/.worktrees/a", f"{main}/.worktrees/a-b"
    git(main, "worktree", "add", "-q", a, "-b", "a")
    git(main, "worktree", "add", "-q", ab, "-b", "a-b")
    trees = r.worktrees(main)

    # A stated workdir places a call for certain, a path in a command does not.
    assert r.codex_place(codex(f'exec({{cmd:"ls",workdir:"{a}/pkg"}})'), main, trees) == [(a, True)]
    assert r.codex_place(codex(f'{{"cmd":"ls","workdir":"{main}"}}'), main, trees) == [(main, True)]
    assert r.codex_place(codex(f"cat {a}/x"), main, trees) == [(a, False)]
    assert r.claude_place(claude(command="cd .worktrees/a-b && ls"), main, trees) == [(ab, False)]
    assert r.claude_place(claude(file_path=f"{main}/x.go"), main, trees) == [(main, False)]
    assert r.claude_place(claude(command="ls .worktrees/gone"), main, trees) == []

    # One look elsewhere is not a switch; leaving a worktree takes longer than entering.
    look, state, home = (a, False), (a, True), (main, False)
    assert r.settle([look], main) == (main, [])
    assert r.settle([look, look], main) == (a, [])
    assert r.settle([state], main) == (a, [])
    assert r.settle([state, home, home], main) == (a, [])
    assert r.settle([state, home, home, home], main) == (main, [a])
    assert r.settle([state, (ab, True)], main) == (ab, [a])

    # Codex writes the log while it is read: a cut last line is skipped.
    log = os.path.join(tmp, "log.jsonl")
    with open(log, "w") as f:
        f.write(json.dumps(codex(f'{{workdir:"{a}"}}')) + '\n{"type":"response_item","payload":{"type":"custom_tool_call"')
    assert r.calls(log, r.codex_place, main, trees) == [(a, True)]

    # The nearest default branch wins over a stale origin; a chosen base wins over both.
    git(main, "update-ref", "refs/remotes/origin/develop", "HEAD")
    git(main, "symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/develop")
    git(a, "commit", "-qsm", "test: upstream", "--allow-empty")
    git(a, "update-ref", "refs/remotes/upstream/develop", "HEAD")
    git(a, "commit", "-qsm", "test: mine", "--allow-empty")
    assert r.base_of(a)[0] == "upstream/develop"
    git(a, "config", "branch.a.herdrBase", "develop")
    assert r.base_of(a)[0] == "develop"
    assert r.base_of(main)[0] == "HEAD"
print("herdr worktree tests passed")
