// Herdr drops a request file naming a worktree, then runs `code <worktree>`. The
// window showing that folder picks the request up and opens all its changes in one
// diff view. The right side is the real file, so language features work in it.

const vscode = require("vscode");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFile } = require("child_process");

const REQUESTS = process.env.HERDR_WORKTREE_REQUESTS || path.join(os.homedir(), ".cache", "herdr-worktree", "requests");
const STALE = 5 * 60 * 1000;

const git = (cwd, ...args) => new Promise((resolve, reject) =>
  execFile("git", ["--no-optional-locks", ...args], { cwd, maxBuffer: 64 << 20 }, (e, out, err) => (e ? reject(new Error(err || e.message)) : resolve(out))));

const real = (p) => { try { return fs.realpathSync(p); } catch { return p; } };
const roots = () => (vscode.workspace.workspaceFolders ?? []).filter((f) => f.uri.scheme === "file").map((f) => real(f.uri.fsPath));

// [{ status, from, to }] between the commit and the files on disk, untracked included.
async function changed(root, commit) {
  const parts = (await git(root, "diff", "--name-status", "-z", "-M", commit, "--")).split("\0");
  const list = [];
  for (let i = 0; parts[i]; ) {
    const status = parts[i++][0];
    const from = parts[i++];
    list.push({ status, from, to: status === "R" || status === "C" ? parts[i++] : from });
  }
  const untracked = (await git(root, "ls-files", "--others", "--exclude-standard", "-z")).split("\0").filter(Boolean);
  for (const file of untracked) list.push({ status: "A", from: file, to: file });
  return list.sort((a, b) => (a.to < b.to ? -1 : 1));
}

async function gitApi(root) {
  const ext = vscode.extensions.getExtension("vscode.git");
  const api = (ext.isActive ? ext.exports : await ext.activate()).getAPI(1);
  // Old contents come from the Git extension, which must know the repo first.
  if (!api.getRepository(vscode.Uri.file(root))) await api.openRepository(vscode.Uri.file(root));
  return api;
}

async function show(root, base, commit) {
  const list = await changed(root, commit);
  if (!list.length) {
    vscode.window.showInformationMessage(`${path.basename(root)}: no changes compared with ${base}.`);
    return list;
  }
  const api = await gitApi(root);
  const uri = (file) => vscode.Uri.file(path.join(root, file));
  await vscode.commands.executeCommand("vscode.changes", `${path.basename(root)} ↔ ${base}`, list.map(({ status, from, to }) => [
    uri(to),
    status === "A" ? undefined : api.toGitUri(uri(from), commit),
    status === "D" ? undefined : uri(to),
  ]));
  return list;
}

async function take(context) {
  let names;
  try { names = fs.readdirSync(REQUESTS).filter((n) => n.endsWith(".json")); } catch { return; }
  for (const name of names) {
    const file = path.join(REQUESTS, name);
    let request;
    try { request = JSON.parse(fs.readFileSync(file, "utf8")); } catch { continue; } // another window took it
    const old = Date.now() - request.at > STALE;
    if (!old && !roots().includes(request.path)) continue;
    try { fs.unlinkSync(file); } catch { continue; }
    if (old) continue;
    await context.workspaceState.update("last", { root: request.path, base: request.base });
    await show(request.path, request.base, request.commit);
  }
}

// Again for the last request's base: HEAD may have moved since.
async function again(context) {
  const last = context.workspaceState.get("last");
  if (!last || !roots().includes(last.root)) {
    vscode.window.showInformationMessage("Open this worktree from Herdr first, or choose a base branch.");
    return;
  }
  await show(last.root, last.base, (await git(last.root, "merge-base", "HEAD", last.base)).trim());
}

async function chooseBase(context) {
  const root = roots()[0];
  if (!root) return;
  const refs = (await git(root, "for-each-ref", "--sort=-committerdate", "--format=%(refname:short)", "refs/heads", "refs/remotes")).split("\n").filter(Boolean);
  const base = await vscode.window.showQuickPick(refs, { placeHolder: "Compare this worktree with" });
  if (!base) return;
  const branch = (await git(root, "branch", "--show-current")).trim();
  // Herdr's sidebar reads the same setting for its +/- counts.
  if (branch) await git(root, "config", `branch.${branch}.herdrBase`, base);
  await context.workspaceState.update("last", { root, base });
  await again(context);
}

const guard = (fn) => async (...args) => {
  try { return await fn(...args); } catch (e) { vscode.window.showErrorMessage(`Herdr Worktree: ${e.message}`); throw e; }
};

function activate(context) {
  fs.mkdirSync(REQUESTS, { recursive: true });
  let queue = Promise.resolve();
  const next = () => (queue = queue.then(() => guard(take)(context)).catch(() => {}));
  const watcher = fs.watch(REQUESTS, next);
  context.subscriptions.push(
    { dispose: () => watcher.close() },
    vscode.commands.registerCommand("herdrWorktree.showChanges", guard(() => again(context))),
    vscode.commands.registerCommand("herdrWorktree.chooseBase", guard(() => chooseBase(context))),
  );
  next();
}

module.exports = { activate };
