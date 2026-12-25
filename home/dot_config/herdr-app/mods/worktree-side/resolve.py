"""Finds the worktree each agent works in, and that worktree's changes.

An agent told to switch worktrees keeps its process in the folder it started in,
so Herdr's cwd never moves. Its session log does say: Codex records a workdir for
each command, Claude Code puts the worktree's path in its tool inputs.

  resolve.py t1 t2 ...        prints {address: {...}} as JSON
  resolve.py --open <folder>  asks VS Code to show that folder's changes
"""

import json
import os
import re
import sqlite3
import subprocess
import sys
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache

HOME = os.path.expanduser("~")
REQUESTS = os.path.join(HOME, ".cache", "herdr-worktree", "requests")
# Consecutive tool calls in a worktree before it counts as a switch. A workdir Codex
# states is enough at once; a path in a command may be only a look.
NAMED = 2
LEAVE = 3
ENOUGH = 40  # placed calls to read back before trusting the answer
WORKDIR = re.compile(r"""\\*["']?\b(?:workdir|cwd)\\*["']?\s*[:=]\s*\\*["']([^"'\\]+)""")


def run(*args, cwd=None):
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True, errors="replace", timeout=20)


def git(cwd, *args):
    r = run("git", "--no-optional-locks", *args, cwd=cwd)
    return r.stdout.rstrip("\n") if r.returncode == 0 else None


@lru_cache(None)
def worktrees(cwd):
    """The checkouts of cwd's repo, longest path first."""
    out = git(cwd, "worktree", "list", "--porcelain")
    paths = [l[9:] for l in (out or "").splitlines() if l.startswith("worktree ")]
    return sorted((p for p in paths if os.path.isdir(p)), key=len, reverse=True)


@lru_cache(None)
def foreign(path):
    """The checkout under another repo's .worktrees that holds path, if it still exists."""
    m = re.match(r"(/.+?/\.worktrees/[^/]+)", path)
    return m[1] if m and os.path.exists(os.path.join(m[1], ".git")) else None


def inside(path, trees):
    path = os.path.normpath(path)
    return next((t for t in trees if path == t or path.startswith(t + "/")), None) or foreign(path)


def mentioned(text, start, trees):
    """The last linked worktree named in text, absolute or relative to start."""
    text = text.replace("$HOME/", HOME + "/").replace("~/", HOME + "/")
    best = None
    for tree in trees:
        if tree == start:
            continue
        names = [tree]
        if tree.startswith(start + "/"):
            names.append(tree[len(start) + 1:])
        for name in names:
            for m in re.finditer(r"(?<![\w.-])" + re.escape(name) + r"(?![\w.-])", text):
                if best is None or m.start() > best[0]:
                    best = (m.start(), tree)
    if best:
        return best[1]
    # This repo may itself sit under a .worktrees folder: its own paths aren't foreign.
    for tree in trees:
        text = text.replace(tree, "")
    others = [t for m in re.findall(r"/[\w./-]+?/\.worktrees/[\w.-]+", text) if (t := foreign(m))]
    return others[-1] if others else None


def strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for v in value.values():
            yield from strings(v)
    elif isinstance(value, list):
        for v in value:
            yield from strings(v)


def codex_place(d, start, trees):
    p = d.get("payload") or {}
    if d.get("type") != "response_item" or p.get("type") not in ("function_call", "custom_tool_call"):
        return []
    raw = p.get("arguments") or p.get("input") or ""
    if not isinstance(raw, str):
        raw = json.dumps(raw)
    dirs = [inside(os.path.join(start, m), trees) for m in WORKDIR.findall(raw)]
    linked = [t for t in dirs if t and t != start]
    if linked:
        return [(linked[-1], True)]
    # A command run from the start folder may still cd or patch elsewhere.
    named = mentioned(raw, start, trees)
    if named:
        return [(named, False)]
    return [(t, True) for t in dirs if t][-1:]


def claude_place(d, start, trees):
    if d.get("type") != "assistant" or d.get("isSidechain"):
        return []
    places = []
    for c in (d.get("message") or {}).get("content") or []:
        if not isinstance(c, dict) or c.get("type") != "tool_use":
            continue
        given = c.get("input") or {}
        path = given.get("file_path") or given.get("notebook_path")
        if isinstance(path, str):
            place = inside(os.path.join(start, path), trees)
        else:
            place = mentioned("\n".join(strings(given)), start, trees)
        if place:
            places.append((place, False))
    return places


def calls(path, place_of, start, trees):
    """(checkout, stated as workdir) of the latest tool calls, oldest first; reads back only as far as needed."""
    size = os.path.getsize(path)
    span = 2 << 20
    while True:
        with open(path, "rb") as f:
            f.seek(max(0, size - span))
            if size > span:
                f.readline()
            places = []
            for line in f:
                if b"tool_use" not in line and b"_call" not in line:
                    continue
                try:
                    places += place_of(json.loads(line), start, trees)
                except ValueError:
                    continue  # the line being written right now
        if len(places) >= ENOUGH or span >= size:
            return places
        span *= 4


def settle(places, start):
    """The current place and the other worktrees worked in, latest first."""
    current, streak, last, seen = start, 0, None, []
    for place, stated in places:
        streak = streak + 1 if place == last else 1
        last = place
        if place != current and streak >= (LEAVE if place == start else 1 if stated else NAMED):
            current = place
        if current != start:
            if current in seen:
                seen.remove(current)
            seen.insert(0, current)
    return current, [s for s in seen if s != current]


def claude_log(pid):
    with open(os.path.join(HOME, ".claude", "sessions", f"{pid}.json")) as f:
        s = json.load(f)
    root = os.path.join(HOME, ".claude", "projects")
    name = s["sessionId"] + ".jsonl"
    direct = os.path.join(root, re.sub(r"[^A-Za-z0-9]", "-", s["cwd"]), name)
    if os.path.exists(direct):
        return direct
    return next((p for d in os.scandir(root) if os.path.exists(p := os.path.join(d.path, name))), None)


def codex_log(cwd, title):
    # The title ends in " | <folder>"; the thread's own name comes before it.
    name = title.rsplit(" | ", 1)[0]
    db = sqlite3.connect(f"file:{HOME}/.codex/state_5.sqlite?mode=ro", uri=True, timeout=2)
    try:
        rows = db.execute("select rollout_path from threads where cwd=? and archived=0 and (name=? or title=?)", (cwd, name, name)).fetchall()
    finally:
        db.close()
    # Two threads with one name: can't tell which, so say so instead of guessing.
    return rows[0][0] if len(rows) == 1 else None


def base_of(top):
    """(ref, commit) to compare with: the nearest default branch, or HEAD on that branch."""
    branch = git(top, "branch", "--show-current") or ""
    chosen = branch and git(top, "config", "--get", f"branch.{branch}.herdrBase")
    if chosen:
        commit = git(top, "merge-base", "HEAD", chosen)
        if commit:
            return chosen, commit
    head = git(top, "symbolic-ref", "--short", "refs/remotes/origin/HEAD")
    names = [head.split("/", 1)[1]] if head else ["main", "master"]
    if branch in names:
        return "HEAD", git(top, "rev-parse", "HEAD")
    best = None
    for name in names:
        for ref in (f"upstream/{name}", f"origin/{name}", name):
            ahead = git(top, "rev-list", "--count", f"{ref}..HEAD", "--")
            if ahead is not None and (best is None or int(ahead) < best[0]):
                best = (int(ahead), ref)
    if best:
        commit = git(top, "merge-base", "HEAD", best[1])
        if commit:
            return best[1], commit
    return "HEAD", git(top, "rev-parse", "HEAD")


@lru_cache(None)
def describe(top):
    ref, commit = base_of(top)
    stat = (git(top, "diff", "--shortstat", commit, "--") if commit else "") or ""
    n = lambda word: int(m[1]) if (m := re.search(r"(\d+) " + word, stat)) else 0
    # git diff leaves untracked files out; their lines (data, logs) would drown the rest.
    new = git(top, "ls-files", "--others", "--exclude-standard", "-z") or ""
    return {"path": top, "branch": git(top, "branch", "--show-current") or "", "base": ref, "commit": commit,
            "added": n("insertion"), "removed": n("deletion"), "new": new.count("\0")}


def resolve(address):
    t = json.loads(run("hc", "get", address, "--json").stdout)
    cwd = t.get("cwd") or HOME
    trees = worktrees(cwd)
    start = inside(cwd, trees)
    if not start:
        return {"known": True, "repo": False}
    app = (t.get("status") or {}).get("app") or ""
    kind = "claude" if app.startswith("claude") else "codex" if app == "codex" else None
    out = {"known": False, "repo": True}
    log = None
    try:
        if kind == "claude":
            log = claude_log(t["foreground"]["pid"])
        elif kind == "codex":
            log = codex_log(cwd, t.get("title") or "")
    except (OSError, KeyError, TypeError, ValueError, sqlite3.Error) as e:
        out["why"] = f"{type(e).__name__}: {e}"
    if not log or not os.path.exists(log):
        return out
    current, others = settle(calls(log, codex_place if kind == "codex" else claude_place, start, trees), start)
    return {**out, "known": True, "linked": current != main_of(start), "others": [os.path.basename(o) for o in others],
            "other_repo": None if main_of(current) == main_of(start) else os.path.basename(main_of(current)), **describe(current)}


@lru_cache(None)
def main_of(cwd):
    common = git(cwd, "rev-parse", "--path-format=absolute", "--git-common-dir") or ""
    return common[:-5] if common.endswith("/.git") else common


def safe(address):
    try:
        return resolve(address)
    except Exception as e:  # one unreadable session must not blank the whole list
        return {"known": False, "why": f"{type(e).__name__}: {e}"}


def open_changes(folder):
    top = git(folder, "rev-parse", "--show-toplevel")
    if not top:
        sys.exit(f"not a git checkout: {folder}")
    d = describe(top)
    os.makedirs(REQUESTS, exist_ok=True)
    name = os.path.join(REQUESTS, uuid.uuid4().hex)
    with open(name + ".tmp", "w") as f:
        json.dump({"path": os.path.realpath(top), "base": d["base"], "commit": d["commit"], "at": int(time.time() * 1000)}, f)
    os.rename(name + ".tmp", name + ".json")
    # Focuses the window already showing this folder, or opens one.
    r = run("code", top)
    if r.returncode:
        os.unlink(name + ".json")
        sys.exit(r.stderr or "couldn't start VS Code")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--open"]:
        open_changes(sys.argv[2])
    else:
        with ThreadPoolExecutor(6) as pool:
            print(json.dumps(dict(zip(sys.argv[1:], pool.map(safe, sys.argv[1:])))))
