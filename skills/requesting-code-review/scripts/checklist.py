#!/usr/bin/env python3
"""按差异生成代码审查清单，逐组给出规则，记录并校验每条结论。

规则和触发条件在 references/checklist.json，细则在同目录的 Markdown 小节。
正式审查使用全部适用规则；自审（start --self）只用数据中 self 列出的核心规则和语言专项。
清单状态写在被审仓库的 tmp/code-review/，目录自带 .gitignore，不进入差异。

脚本只能证明每条适用规则都有结论、证据位置真实存在且对应当前代码，不能证明判断正确。
"""

import argparse
import contextlib
import fcntl
import fnmatch
import hashlib
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

REFERENCES = Path(__file__).resolve().parent.parent / "references"
STATE_DIR = "tmp/code-review"
MARKER = "review-checklist: "
MIN_NOTE = 6
# 同一段说明套用到很多规则，说明没有逐条核对。
MAX_SAME_NOTE = 3
# Codex 会截掉过长输出的中间部分，单批输出不得超过这个字节数。
MAX_BATCH = 10000
LIST_LIMIT = 80
EVIDENCE = re.compile(r"^(base:)?(.+?)(?::(\d+)(?:-(\d+))?)?$")


class UserError(Exception):
    pass


# ---------- 规则数据 ----------

def load_rules():
    data = json.loads((REFERENCES / "checklist.json").read_text(encoding="utf-8"))
    groups = {group["id"]: group for group in data["groups"]}
    for group in groups.values():
        group["self"] = [rule[0] for rule in group["rules"]
                         if group["id"] in data["self"]["groups"] or rule[0] in data["self"]["rules"]]
    selected = {rule_id for group in groups.values() for rule_id in group["self"]}
    unknown = {*data["self"]["groups"]} - groups.keys() | {*data["self"]["rules"]} - selected
    if unknown:
        raise UserError(f"self 引用了不存在的规则：{'、'.join(sorted(unknown))}")
    return groups, data["guides"], data["unlisted"]


def sections(name):
    """返回 {二级标题: 小节全文}，忽略代码块里的 ##。"""
    result, title, fenced = {}, None, False
    for line in (REFERENCES / name).read_text(encoding="utf-8").splitlines():
        if line.startswith("```"):
            fenced = not fenced
        if line.startswith("## ") and not fenced:
            title = line[3:].strip()
            result[title] = []
        if title:
            result[title].append(line)
    return {key: "\n".join(value).strip() for key, value in result.items()}


def lint():
    groups, guides, unlisted = load_rules()
    errors, cited, seen = [], set(unlisted), set()
    for group in groups.values():
        cited.update(group["refs"])
        for rule_id, _ in group["rules"]:
            if rule_id in seen or not re.fullmatch(group["id"] + r"-\d\d", rule_id):
                errors.append(f"规则 ID 重复或前缀不符：{rule_id}")
            seen.add(rule_id)
        if group["when"] != "always" and group["when"].get("same_as", group["id"]) not in groups:
            errors.append(f"{group['id']}: same_as 指向不存在的规则组")
    for refs in guides.values():
        cited.update(refs)
    names = {ref.split("#")[0] for ref in cited}
    actual = {f"{name}#{title}" for name in names if (REFERENCES / name).is_file() for title in sections(name)}
    errors += [f"引用的小节不存在：{ref}" for ref in sorted(cited - actual)]
    errors += [f"小节没有规则引用，审查时不会读到：{ref}" for ref in sorted(actual - cited) if not ref.endswith("#目录")]
    if not errors:
        for group in groups.values():
            size = len(render_group(group, guides, None).encode())
            if size > MAX_BATCH:
                errors.append(f"{group['id']}: 单批输出 {size} 字节，超过 {MAX_BATCH}，需要拆分")
    return errors


# ---------- 代码快照 ----------

def git(root, *args, check=True):
    result = subprocess.run(["git", "-C", str(root), *args], capture_output=True)
    if check and result.returncode:
        raise UserError(f"git {' '.join(args)} 失败：{result.stderr.decode(errors='replace').strip()}")
    return result.stdout if result.returncode == 0 else None


def commit(root, ref):
    return git(root, "rev-parse", "--verify", f"{ref}^{{commit}}").decode().strip()


def merge_base(root, base_ref, head):
    return git(root, "merge-base", commit(root, base_ref), head or "HEAD").decode().strip()


def split_z(data):
    return [item for item in data.decode("utf-8", "surrogateescape").split("\0") if item]


def scan(root, base, head):
    """返回 {路径: 内容指纹}，覆盖 base 到 head（或工作区）的全部变更。"""
    args = ["diff", "--name-only", "--no-renames", "-z", base]
    paths = split_z(git(root, *args, *([head] if head else []), "--"))
    if head is None:
        paths += split_z(git(root, "ls-files", "--others", "--exclude-standard", "-z"))
    return {path: fingerprint(root, head, path) for path in sorted(set(paths)) if not path.startswith(STATE_DIR + "/")}


def fingerprint(root, head, path):
    if head:
        entry = git(root, "ls-tree", "-z", head, "--", path)
        return hashlib.sha256(entry).hexdigest() if entry else "deleted"
    target = Path(root) / path
    if target.is_symlink():
        return "link:" + os.readlink(target)
    if target.is_dir():  # 子模块
        state = git(target, "rev-parse", "HEAD") + git(target, "status", "--porcelain=v1", "-z")
        return "submodule:" + hashlib.sha256(state).hexdigest()
    if not target.exists():
        return "deleted"
    return hashlib.sha256(target.read_bytes()).hexdigest()


def read_file(state, path, from_base):
    ref = state["base"] if from_base else state["head"]
    if ref:
        return git(state["root"], "show", f"{ref}:{path}", check=False)
    root = Path(state["root"]).resolve()
    target = root / path
    if root not in target.resolve().parents or not target.is_file():
        return None
    return target.read_bytes()


# ---------- 清单状态 ----------

@contextlib.contextmanager
def locked(path):
    with open(path.with_name("lock"), "w") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        yield


def save(path, state):
    temporary = path.with_name("state.json.new")
    stored = {key: value for key, value in state.items() if key != "root"}
    temporary.write_text(json.dumps(stored, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    temporary.replace(path)


def load(path):
    state = json.loads(path.read_text(encoding="utf-8"))
    # 仓库位置只由清单所在目录决定，不信任文件内容。
    state["root"] = str(path.parents[3])
    return state


def find_state(explicit):
    if explicit:
        path = Path(explicit).absolute()
        if not path.is_file():
            raise UserError(f"清单不存在：{path}")
        return path
    root = Path(git(".", "rev-parse", "--show-toplevel").decode().strip())
    found = sorted((root / STATE_DIR).glob("*/state.json"))
    if not found:
        raise UserError("当前仓库没有审查清单，先运行 start")
    return found[-1]


def matches(path, pattern):
    return fnmatch.fnmatchcase(path, pattern) or fnmatch.fnmatchcase(path.rsplit("/", 1)[-1], pattern)


def applies(group, state):
    """True 适用、False 不适用、None 还没判断。"""
    if state["self"] and not group["self"]:
        return False
    when = group["when"]
    if when == "always":
        return True
    if "globs" in when:
        return any(matches(path, glob) for path in state["files"] for glob in when["globs"])
    answer = state["groups"].get(when.get("same_as", group["id"]))
    return answer and answer["applies"]


def active_rules(group, state):
    """返回本次清单在该组中要回答的规则。"""
    if not applies(group, state):
        return []
    return [rule for rule in group["rules"] if not state["self"] or rule[0] in group["self"]]


def pending(state, groups):
    """返回还没完成的 (变更文件, 待判断规则组, 待答规则)。"""
    files = [path for path in state["files"] if path not in state["reviewed"]]
    undecided = [gid for gid, group in groups.items() if applies(group, state) is None and "ask" in group["when"]]
    rules = [rule[0] for group in groups.values() for rule in active_rules(group, state) if rule[0] not in state["rules"]]
    return files, undecided, rules


def differing(before, after):
    return {path for path in {*before, *after} if before.get(path) != after.get(path)}


def changed_paths(state):
    if state["head"]:
        return []
    return sorted(differing(state["files"], scan(state["root"], state["base"], None)))


def status(state, groups):
    files, undecided, rules = pending(state, groups)
    changed = [] if state["abandoned"] else changed_paths(state)
    return {
        "self": state["self"],
        "complete": bool(state["abandoned"]) or not (files or undecided or rules or changed),
        "abandoned": state["abandoned"], "files": files, "groups": undecided, "rules": rules, "changed": changed,
        "remaining": len(files) + len(undecided) + len(rules) + len(changed),
    }


# ---------- 输出 ----------

def brief(items, limit=LIST_LIMIT):
    text = "、".join(items[:limit])
    return text + (f"，另有 {len(items) - limit} 项" if len(items) > limit else "")


def render_group(group, guides, state):
    lines = [f"## {group['id']} {group['title']}", ""]
    rules = group["rules"] if state is None else [rule for rule in active_rules(group, state) if rule[0] not in state["rules"]]
    lines += [f"- {rule_id} {text}" for rule_id, text in rules]
    if group.get("any_evidence"):
        lines.append("\n本组证据除文件位置外，也可以写 cmd:<命令和结果> 或 url:<链接>。")
    lines.append("\n# 细则（用于查找候选，结论仍按上面的规则编号填写）\n")
    for ref in group["refs"] + guides.get(group["id"], []):
        name, title = ref.split("#", 1)
        lines += [sections(name)[title], ""]
    return "\n".join(lines).rstrip()


RECORD_HELP = """记录方法：checklist.py record <<'JSON'
{"rules": [
  {"id": "COR-01", "result": "pass", "evidence": ["src/a.go:42"], "note": "核对了什么，为什么成立"},
  {"id": "COR-02", "result": "issue", "evidence": ["src/a.go:50-58"], "note": "触发条件、影响和复现结果"},
  {"id": "COR-06", "result": "na", "note": "不适用的具体原因"}]}
JSON
result：issue 有问题，pass 已检查且无问题，na 不适用。已删除的代码写 base:路径:行号。"""


def print_next(state, groups, guides):
    files, undecided, rules = pending(state, groups)
    if files or undecided:
        print("先确认变更文件和适用范围。\n")
        if files:
            print(f"待确认的变更文件（{len(files)}）：")
            print("\n".join(f"- {path}" for path in files[:LIST_LIMIT]))
            if len(files) > LIST_LIMIT:
                print(f"- 另有 {len(files) - LIST_LIMIT} 个，记录后再次运行 next 查看")
        if undecided:
            print("\n待判断的规则组：")
            print("\n".join(f"- {gid} {groups[gid]['when']['ask']}" for gid in undecided))
        print("""
通读差异后记录：checklist.py record <<'JSON'
{"files": [{"path": "src/*.go", "status": "reviewed"}, {"path": "go.sum", "status": "skipped", "note": "锁文件，已核对与 go.mod 一致"}],
 "groups": [{"id": "SEC", "applies": true, "note": "新增了上传接口"}, {"id": "PERF", "applies": false, "note": "只改了文案，没有 I/O"}]}
JSON
path 可用通配符。status：reviewed 已审查，context 仅作上下文，skipped 有理由跳过；后两种必须写 note。""")
        return
    if rules:
        group = groups[rules[0].rsplit("-", 1)[0]]
        print(f"还剩 {len(rules)} 条规则，本批是 {group['id']}。逐条核对代码后再记录。\n")
        print(RECORD_HELP + "\n")
        print(render_group(group, guides, state))
        return
    print("清单已填完，运行 check 确认，再运行 report 取得汇总。")


def summary(result):
    if result["abandoned"]:
        return f"清单已放弃：{result['abandoned']}"
    if result["complete"]:
        return "清单完整，且与当前代码一致。"
    labels = (("changed", "记录后又变化的文件，先运行 refresh"), ("files", "未确认的变更文件"),
              ("groups", "未判断的规则组"), ("rules", "未回答的规则"))
    return "\n".join([f"审查未完成，还差 {result['remaining']} 项。",
                      *(f"- {label}：{brief(result[key])}" for key, label in labels if result[key])])


def print_report(state, groups):
    texts = {rule_id: text for group in groups.values() for rule_id, text in group["rules"]}
    result = status(state, groups)
    count = {kind: [i for i, r in state["rules"].items() if r["result"] == kind] for kind in ("issue", "pass", "na")}
    print("类型：" + ("自审" if state["self"] else "正式审查"))
    print(f"范围：{state['base'][:12]} 到 {(state['head'] or '工作区')[:12]}，{len(state['files'])} 个文件")
    print(f"规则：{len(count['issue'])} 条有问题，{len(count['pass'])} 条已检查无问题，{len(count['na'])} 条不适用")
    print(summary(result))
    for kind, title in (("issue", "有问题"), ("na", "不适用"), ("pass", "已检查，无问题")):
        if count[kind]:
            print(f"\n{title}：")
        for rule_id in sorted(count[kind]):
            item = state["rules"][rule_id]
            where = f"（{'，'.join(item['evidence'])}）" if item["evidence"] else ""
            print(f"- {rule_id} {texts.get(rule_id, '')} {item['note']}{where}")
    skipped = [f"- {gid} {answer['note']}" for gid, answer in state["groups"].items() if not answer["applies"]]
    if skipped:
        print("\n判断为不适用的规则组：\n" + "\n".join(skipped))
    partial = [f"- {path} {item['note']}" for path, item in state["reviewed"].items() if item["status"] != "reviewed"]
    if partial:
        print("\n没有逐行审查的文件：\n" + "\n".join(partial))


# ---------- 记录与校验 ----------

def note_error(note):
    if not isinstance(note, str) or len(note.strip()) < MIN_NOTE:
        return f"note 至少 {MIN_NOTE} 个字，写清具体内容"
    return None


def evidence_error(state, item, any_evidence):
    if not isinstance(item, str) or not item.strip():
        return "证据必须是非空字符串"
    if item.startswith(("cmd:", "url:")):
        if not any_evidence:
            return f"本组证据必须是文件位置：{item}"
        return None if len(item) > 8 else f"证据太短：{item}"
    from_base, path, start, end = EVIDENCE.match(item).groups()
    content = read_file(state, path, bool(from_base))
    if content is None:
        return f"文件不存在：{item}"
    if b"\0" in content or not content:
        return None
    if start is None:
        return f"缺少行号：{item}"
    first, last = int(start), int(end or start)
    total = len(content.splitlines())
    if not 1 <= first <= last <= total:
        return f"行号超出范围（共 {total} 行）：{item}"
    return None


def rule_error(state, groups, item):
    rule_id = item.get("id")
    group = groups.get(str(rule_id).rsplit("-", 1)[0])
    if not group or rule_id not in [rule[0] for rule in group["rules"]]:
        return "没有这条规则"
    if rule_id not in [rule[0] for rule in active_rules(group, state)]:
        return "这条规则不在本次清单内，或所在的组还没判断"
    result, evidence, note = item.get("result"), item.get("evidence", []), item.get("note")
    if result not in ("issue", "pass", "na"):
        return "result 只能是 issue、pass 或 na"
    if not isinstance(evidence, list):
        return "evidence 必须是数组"
    error = note_error(note)
    if error:
        return error
    if result != "na" and not evidence:
        return "issue 和 pass 必须附证据"
    for entry in evidence:
        error = evidence_error(state, entry, group.get("any_evidence"))
        if error:
            return error
    same = [key for key, value in state["rules"].items() if key != rule_id and value["note"] == note.strip()]
    if len(same) >= MAX_SAME_NOTE:
        return f"同一段说明已用于 {'、'.join(same)}，请针对这条规则单独说明"
    return None


def record(state, groups, data):
    """保存合格的条目，返回不合格条目的错误。"""
    if not isinstance(data, dict) or not data or set(data) - {"files", "groups", "rules"}:
        raise UserError("输入必须是 JSON 对象，只能包含 files、groups、rules")
    for key, entries in data.items():
        if not isinstance(entries, list) or not all(isinstance(entry, dict) for entry in entries):
            raise UserError(f"{key} 必须是对象数组")
    errors = []
    for item in data.get("files", []):
        pattern, kind, note = item.get("path"), item.get("status"), item.get("note", "")
        paths = [path for path in state["files"] if path == pattern or matches(path, str(pattern))]
        error = None
        if not paths:
            error = "没有匹配的变更文件"
        elif kind not in ("reviewed", "context", "skipped"):
            error = "status 只能是 reviewed、context 或 skipped"
        elif kind != "reviewed" or set(paths) & set(state["added_later"]):
            error = note_error(note)
        if error:
            errors.append(f"文件 {pattern}: {error}")
            continue
        state["reviewed"].update({path: {"status": kind, "note": note} for path in paths})
    for item in data.get("groups", []):
        gid = item.get("id")
        if gid not in groups or "ask" not in groups[gid]["when"]:
            errors.append(f"规则组 {gid}: 不是需要判断的规则组")
        elif not isinstance(item.get("applies"), bool):
            errors.append(f"规则组 {gid}: applies 必须是 true 或 false")
        elif note_error(item.get("note")):
            errors.append(f"规则组 {gid}: {note_error(item.get('note'))}")
        else:
            state["groups"][gid] = {"applies": item["applies"], "note": item["note"].strip()}
    for item in data.get("rules", []):
        error = rule_error(state, groups, item)
        if error:
            errors.append(f"规则 {item.get('id')}: {error}")
        else:
            state["rules"][item["id"]] = {"result": item["result"], "evidence": item.get("evidence", []),
                                          "note": item["note"].strip()}
    return errors


def refresh(state, head):
    """重新读取代码，只作废受变化影响的结论。"""
    if head and not state["head"]:
        raise UserError("工作区清单不接受 --head")
    new_head = commit(state["root"], head) if head else state["head"]
    # 分支合入主分支后共同祖先会前移；沿用旧基准会把主分支的改动算进来。
    base = merge_base(state["root"], state["base_ref"], new_head) if state["base_ref"] else state["base"]
    current = scan(state["root"], base, new_head)
    changed = differing(state["files"], current)
    dropped = [rule_id for rule_id, item in state["rules"].items()
               if any(not e.startswith(("cmd:", "url:", "base:")) and EVIDENCE.match(e).group(2) in changed
                      for e in item["evidence"])]
    if base != state["base"]:
        dropped += [rule_id for rule_id, item in state["rules"].items()
                    if rule_id not in dropped and any(e.startswith("base:") for e in item["evidence"])]
    # 命令证据来自变化前的代码，需要重跑。
    if changed:
        dropped += [rule_id for rule_id, item in state["rules"].items()
                    if rule_id not in dropped and any(e.startswith("cmd:") for e in item["evidence"])]
        # 新代码可能让原本不适用的规则组变得适用。
        state["groups"] = {gid: answer for gid, answer in state["groups"].items() if answer["applies"]}
    for rule_id in dropped:
        del state["rules"][rule_id]
    state["added_later"] = sorted({*state["added_later"], *(current.keys() - state["files"].keys())} & current.keys())
    state["reviewed"] = {path: item for path, item in state["reviewed"].items() if path in current and path not in changed}
    state["files"], state["base"], state["head"] = current, base, new_head
    return sorted(changed), sorted(dropped)


def start(args):
    root = git(args.repo, "rev-parse", "--show-toplevel").decode().strip()
    head = commit(root, args.head) if args.head else None
    if head and not args.base:
        raise UserError("指定 --head 时必须同时指定 --base")
    base = merge_base(root, args.base, head) if args.base else commit(root, "HEAD")
    files = scan(root, base, head)
    if not files:
        raise UserError("没有找到变更；已提交的改动用 --base 指定基准分支")
    parent = Path(root) / STATE_DIR
    if parent.resolve() != Path(root).resolve() / STATE_DIR:
        raise UserError(f"{parent} 经过软链接，拒绝写入")
    parent.mkdir(parents=True, exist_ok=True)
    (parent / ".gitignore").write_text("*\n", encoding="utf-8")
    directory = parent / datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
    directory.mkdir()
    state = {"root": root, "self": args.self_review, "base_ref": args.base, "base": base, "head": head, "files": files, "added_later": [], "reviewed": {},
             "groups": {}, "rules": {}, "abandoned": ""}
    save(directory / "state.json", state)
    return directory / "state.json", state


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--state", help="清单路径，默认取当前仓库最近一份")
    commands = parser.add_subparsers(dest="command", required=True)
    item = commands.add_parser("start", help="按差异新建清单")
    item.add_argument("--repo", default=".")
    item.add_argument("--base", help="基准分支或提交；省略时审查工作区相对 HEAD 的改动")
    item.add_argument("--head", help="审查指定提交，不读取工作区")
    item.add_argument("--self", dest="self_review", action="store_true", help="开发完成后的自审，只用核心规则和语言专项")
    commands.add_parser("next", help="给出下一批未完成的规则和细则")
    commands.add_parser("show", help="查看指定规则组").add_argument("group")
    commands.add_parser("record", help="从标准输入读取 JSON 结论")
    commands.add_parser("refresh", help="代码变化后作废受影响的结论").add_argument("--head")
    commands.add_parser("check", help="检查清单是否完整").add_argument("--json", action="store_true")
    commands.add_parser("report", help="汇总结论")
    commands.add_parser("abandon", help="用户取消审查时放弃清单").add_argument("note")
    commands.add_parser("lint", help="检查规则数据与细则是否对应")
    return parser.parse_args()


def run(args):
    if args.command == "lint":
        errors = lint()
        print("\n".join(errors) if errors else "review checklist lint passed")
        return bool(errors)
    groups, guides, _ = load_rules()
    if args.command == "start":
        path, state = start(args)
        print(f"{MARKER}{path}")
        print_next(state, groups, guides)
        return 0
    path = find_state(args.state)
    with locked(path):
        state = load(path)
        if args.command == "check" and args.json:
            result = status(state, groups)
            print(json.dumps({**result, "summary": summary(result)}, ensure_ascii=False))
            return not result["complete"]
        print(f"{MARKER}{path}")
        if args.command == "next":
            print_next(state, groups, guides)
        elif args.command == "show":
            if args.group not in groups:
                raise UserError(f"没有规则组 {args.group}，可选：{'、'.join(groups)}")
            print(render_group(groups[args.group], guides, None))
        elif args.command == "record":
            try:
                data = json.load(sys.stdin)
            except json.JSONDecodeError as error:
                raise UserError(f"JSON 无法解析：{error}") from error
            errors = record(state, groups, data)
            save(path, state)
            if errors:
                print("以下条目未保存，其余已保存：\n- " + "\n- ".join(errors))
            print(summary(status(state, groups)))
            return bool(errors)
        elif args.command == "refresh":
            changed, dropped = refresh(state, args.head)
            save(path, state)
            print(f"变化的文件：{brief(changed) or '无'}\n需要重查的规则：{brief(dropped) or '无'}")
            print(summary(status(state, groups)))
        elif args.command == "check":
            result = status(state, groups)
            print(summary(result))
            return not result["complete"]
        elif args.command == "report":
            print_report(state, groups)
        elif args.command == "abandon":
            error = note_error(args.note)
            if error:
                raise UserError(error)
            state["abandoned"] = args.note.strip()
            save(path, state)
            print("清单已放弃，最终回复须写明“审查未完成”和原因。")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(int(run(parse_args())))
    except UserError as problem:
        print(f"错误：{problem}", file=sys.stderr)
        sys.exit(2)
