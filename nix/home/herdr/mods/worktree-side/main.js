// Projects: every space with its agents under it. A row's second line is where the
// agent works now. That is not always its terminal's folder: an agent told to switch
// worktrees stays in the folder it started in, so resolve.py reads its session log.

import { View, div, svg, image } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { agents, terminals, panes, spaces, machines, run, exec, appHome, checking, theme, shared, setShared, setAgentOrder, openOverlay, window, layout, keys, settings } from "herdr";

const RANK = { blocked: 4, done: 3, working: 2, idle: 1 };
const RESTING = 12 * 3600000; // idle this long folds away
const ACTIVE_EVERY = 10000, ALL_EVERY = 60000;
const PALETTE = ["ansi6", "ansi3", "ansi4", "ansi5", "ansi2", "ansi1"];
// The same avatar colors as the shipped mods that draw spaces.
const MARK = { ansi6: "#22a99a", ansi3: "#e3814f", ansi4: "#5b8def", ansi5: "#8b7cf6", ansi2: "#3fae6a", ansi1: "#d9649a" };

const SLIDE_SPEED = 40, SLIDE_REST = 700; // pixels a second; ms held at each end
const INDENT = 20; // sessions sit under their project's name, not under its avatar
const TEXT = 31; // from a session row's edge to its text, past the icon

const MODIFIERS = ["super", "ctrl", "alt", "shift", "cmd"]; // the order each system writes them
const ARROWS = { up: "↑", down: "↓", left: "←", right: "→" };
const MAC_KEYS = { cmd: "⌘", ctrl: "⌃", alt: "⌥", shift: "⇧", ...ARROWS };
const PC_KEYS = { ctrl: "Ctrl", alt: "Alt", shift: "Shift", super: "Super", ...ARROWS };

let bindings = []; // keys(), read once per render: it is slow, and every tooltip asks

// The key bound to an action, as this system writes it; null when keys.json binds none.
function shortcut(action) {
  const bound = bindings.find((k) => k.section === "global" && k.action === action)?.keys;
  if (!bound) return null;
  const mac = window()?.platform === "macos", names = mac ? MAC_KEYS : PC_KEYS;
  const parts = bound.split("-"), key = parts.pop();
  return [...parts.sort((a, b) => MODIFIERS.indexOf(a) - MODIFIERS.indexOf(b)), key].map((part) => names[part] ?? part.toUpperCase()).join(mac ? "" : "+");
}

// A tooltip: the text, then a line for each [action, what it does] that has a key.
const withKeys = (text, ...pairs) => [text, ...pairs.map(([action, does]) => [shortcut(action), does]).filter(([key]) => key).map((pair) => pair.join(" "))].join("\n");

const base = (path) => path.replace(/\/+$/, "").split("/").pop();
const chrome = (name) => svg(name.includes("/") ? name : `mods/workspace-chrome/${name}.svg`).flex_none();
const chevron = (open) => `chevron-${open ? "down" : "right"}`;
const fill = (text) => div().flex_1().min_w(0).truncate().child(text); // takes the room left, cut short
const note = (text, color) => div().flex_none().text_color(color).child(text); // keeps its width
const subRow = (id) => h_flex().id(id).h(24).flex_none().ml(INDENT).pl(TEXT).pr(6).items_center().rounded(7).cursor_pointer();

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}
const narrow = () => (find(layout(), "sidebar")?.size?.px ?? Infinity) < 160;

function stored(key) {
  try { return new Set(JSON.parse(localStorage.getItem(key) ?? "[]")); } catch { return new Set(); }
}

function duration(ms) {
  const m = Math.floor(ms / 60000);
  if (m < 1) return "<1m";
  if (m < 60) return `${m}m`;
  const h = Math.floor(m / 60);
  return h < 24 ? `${h}h` : `${Math.floor(h / 24)}d`;
}

// A tab's own name, else the agent's live title without its status mark or the
// " | folder" Codex appends.
function title(a) {
  const tab = spaces().flatMap((s) => s.tabs).find((t) => t.id === a.tab);
  if (tab?.named && tab.name !== a.program.name) return tab.name;
  const live = (a.title ?? "").replace(/^(?:\[ [!.] \] |[^\p{L}\p{N}\p{Ps}\p{Pi}])+/u, "").replace(/ \| [^|]+$/, "").trim();
  return live || a.program.name;
}

function icon(p, size, color) {
  if (!p?.icon) return chrome("terminal").size(size).text_color(color);
  return p.tint ? svg(p.icon).size(size).flex_none().text_color(color) : image(p.icon).w(size).h(size).flex_none();
}

// These two stay in this file: where Home Manager links each file, Herdr refuses to
// import a neighbour, as the link leads out of its folder.

// Space ids, last used first (recent: ids in that order). Each machine keeps its own
// places in the list, and spaces not used yet follow in the order they had.
function byUse(spaces, recent) {
  const rank = (s) => (recent.includes(s.id) ? recent.indexOf(s.id) : recent.length);
  const sorted = [...spaces].sort((a, b) => rank(a) - rank(b));
  return spaces.map((s) => sorted.splice(sorted.findIndex((k) => k.machine === s.machine), 1)[0].id);
}

// The space.move calls that turn one order into the other; each counts on those before it.
function moves(from, to) {
  const order = [...from], calls = [];
  to.forEach((id, i) => {
    if (order[i] === id) return;
    order.splice(order.indexOf(id), 1);
    order.splice(i, 0, id);
    calls.push({ id, index: i + 1 });
  });
  return calls;
}

export default class Projects extends View {
  init(_props, cx) {
    this.unfolded = stored("unfolded"); // spaces showing their resting agents
    this.folded = stored("folded"); // spaces showing only their title
    this.closed = stored("closed"); // machines folded away
    this.recent = [...stored("recent")]; // space ids, last used first
    this.widths = {}; // the hovered row's texts -> their width and the room they have
    this.drag = null; // { from, machine, over }: the space held by its title, and the one it is over
    this.seen = {}; // agent -> its status at the last look
    this.allAt = 0;
    this.activeAt = 0;
    if (checking()) return;
    cx.timer.every(1000, (cx) => { this.use(); this.look(cx); });
  }

  toggle(name, id, cx) {
    const set = this[name];
    if (!set.delete(id)) set.add(id);
    localStorage.setItem(name, JSON.stringify([...set]));
    cx.notify();
  }

  // Looks again at agents whose turn just started or ended, at working ones every
  // 10 seconds, and at everyone each minute while the window is in front.
  look(cx) {
    if (this.busy || !window()?.visible) return;
    const now = Date.now(), list = agents().filter((a) => !a.address.includes("/"));
    const due = new Set(list.filter((a) => this.seen[a.address] !== a.status).map((a) => a.address));
    if (now - this.activeAt > ACTIVE_EVERY) {
      this.activeAt = now;
      for (const a of list) if (a.status === "working") due.add(a.address);
    }
    if (window().active && now - this.allAt > ALL_EVERY) {
      this.allAt = now;
      for (const a of list) due.add(a.address);
    }
    this.seen = Object.fromEntries(list.map((a) => [a.address, a.status]));
    if (!due.size) return;
    this.busy = true;
    cx.spawn(async () => {
      try {
        const r = await exec("python3", ["-I", `${appHome()}/mods/worktree-side/resolve.py`, ...due]);
        if (r.code !== 0) throw new Error(r.stderr);
        const kept = shared("worktrees") ?? {}, live = new Set(agents().map((a) => a.address));
        const next = Object.fromEntries(Object.entries({ ...kept, ...JSON.parse(r.stdout) }).filter(([k]) => live.has(k)));
        if (JSON.stringify(next) !== JSON.stringify(kept)) setShared("worktrees", next);
      } catch (e) {
        console.log(`worktree-side: ${e.message ?? e}`);
      } finally {
        this.busy = false;
      }
    });
  }

  colors() {
    const kept = { ...(shared("space.colors") ?? {}) };
    let changed = false;
    for (const s of spaces()) {
      if (kept[s.id] || s.name === "~") continue;
      const uses = (c) => Object.values(kept).filter((v) => v === c).length;
      kept[s.id] = PALETTE.reduce((best, c) => (uses(c) < uses(best) ? c : best));
      changed = true;
    }
    if (changed) setShared("space.colors", kept);
    return kept;
  }

  tint(t, s, colors) {
    const c = colors[s.id] ?? "ansi6";
    return s.name === "~" ? t.dim : c.startsWith("#") ? c : MARK[c] ?? t[c];
  }

  avatar(s, tint) {
    return h_flex().size(18).flex_none().rounded(5).items_center().justify_center().bg(tint)
      .text_size(10.5).font_bold().text_color("#ffffff").child([...s.name][0]?.toUpperCase() ?? "?");
  }

  status(t, status) {
    if (status === "working") return chrome("spinner").size(12).text_color(t.working).spin(900);
    if (status === "blocked" || status === "done") return div().size(7).mx(2.5).flex_none().rounded(4).bg(t[status]);
    return div().size(7).mx(2.5).flex_none().rounded(4).border(1.5).border_color(t.idle ?? t.dim);
  }

  // Text that doesn't fit: cut short at rest, sliding to its end and back under the pointer.
  slide(key, sliding, el) {
    if (!sliding) return div().min_w(0).truncate().child(el);
    const w = this.widths[key] ??= {}, over = Math.max(0, (w.text ?? 0) - (w.box ?? Infinity));
    const measure = (part) => (size, cx) => { w[part] = size.width / settings().zoom; cx.notify(); };
    const moving = (over / SLIDE_SPEED) * 1000, at = (Date.now() - this.hoveredAt) % (moving + 2 * SLIDE_REST);
    const x = over > 1 ? Math.min(over, Math.max(0, (at - SLIDE_REST) / 1000) * SLIDE_SPEED) : 0;
    return h_flex().min_w(0).overflow_hidden().on_size_change(measure("box"))
      .child(h_flex().relative().left(-x).flex_none().whitespace_nowrap().on_size_change(measure("text")).child(el));
  }

  hover(id, on, cx) {
    if (on) this.hovered = id;
    else if (this.hovered === id) this.hovered = null;
    cx.notify();
  }

  hoverAgent(address, on, cx) {
    this.hover(address, on, cx);
    if (!on) return;
    this.hoveredAt = Date.now();
    this.widths = {};
    this.sliding?.cancel();
    this.sliding = cx.timer.every(40, (cx) => {
      if (this.hovered !== address) return this.sliding.cancel();
      if (Object.values(this.widths).some((w) => w.text > w.box + 1)) cx.notify();
    });
  }

  // Where the agent works: a linked worktree by name, else its checkout's branch.
  place(t, a, w, hovered) {
    const line = h_flex().flex_1().min_w(0).gap(7).items_center().text_size(11.5).text_color(t.dim);
    const plain = (text) => line.child(div().min_w(0).truncate().child(text));
    if (a.address.includes("/")) return plain("远程机器，未识别");
    if (!w) return plain("…");
    if (w.repo === false) return plain(base(panes().find((p) => p.pane === a.pane)?.cwd ?? "") || "~");
    if (!w.known) return plain("未识别");
    // The name comes first and shrinks last; what else there is to know waits in the tooltip.
    const more = [w.path, `对比 ${w.base}`, w.new > 0 && `${w.new} 个新文件未跟踪`, w.others?.length > 0 && `还用过 ${w.others.join("、")}`].filter(Boolean).join("\n");
    return line.id(`place-${a.address}`).tooltip(more)
      .when(w.linked, (el) => el.child(h_flex().flex_initial().min_w(0).gap(4).items_center().text_color(t.ansi5)
        .child(chrome("git-branch").size(12)).child(this.slide("tree", hovered, base(w.path)))))
      .when(!w.linked, (el) => el.child(this.slide("tree", hovered, `主目录 ${w.branch || "(detached)"}`)))
      .when(Boolean(w.other_repo), (el) => el.child(this.slide("repo", hovered, w.other_repo)))
      .when(w.added > 0, (el) => el.child(note(`+${w.added}`, t.ansi2)))
      .when(w.removed > 0, (el) => el.child(note(`−${w.removed}`, t.ansi1)));
  }

  small(t, id, name, tip, action) {
    return div().id(id).flex_none().p(2).rounded(4).text_color(t.dim).cursor_pointer().tooltip(tip)
      .hover((s) => s.bg(t.hover).text_color(t.foreground))
      .on_click((_e, cx) => { cx.stop_propagation(); action(cx); })
      .child(chrome(name).size(14));
  }

  agentRow(t, a) {
    const w = (shared("worktrees") ?? {})[a.address], hovered = this.hovered === a.address;
    const quiet = a.status === "idle" && !a.focused, name = title(a);
    return h_flex().id(`agent-${a.address}`).ml(INDENT).pl(8).pr(6).py(4).gap(8).items_start().flex_none().rounded(8).cursor_pointer()
      .when(a.focused, (el) => el.bg(t.selected)).hover((s) => s.bg(a.focused ? t.selected : t.hover))
      .on_hover((on, cx) => this.hoverAgent(a.address, on, cx))
      .on_click(() => run("pane.focus", { pane: a.pane }))
      .child(div().pt(1).flex_none().child(icon(a.program, 15, t.foreground)))
      .child(v_flex().flex_1().min_w(0).gap(1)
        .child(h_flex().h(19).gap(7).items_center()
          .child(div().id(`title-${a.address}`).flex_1().min_w(0).text_color(quiet ? t.muted : t.foreground)
            .tooltip(withKeys(name, ["agent.next", "下一个会话"], ["agent.prev", "上一个会话"])).child(this.slide("title", hovered, name)))
          .when(a.pinned || hovered, (el) => el.child(this.small(t, `pin-${a.address}`, a.pinned && hovered ? "pin-off" : "pin", a.pinned ? "取消置顶" : "置顶",
            () => run("terminal.pin", { terminal: a.address, pinned: !a.pinned }))))
          .when(a.status === "blocked", (el) => el.child(note("等你", t.blocked).text_size(11)))
          .when(a.since !== null, (el) => el.child(note(duration(Date.now() - a.since), t.dim).text_size(11)))
          .child(this.status(t, a.status)))
        .child(h_flex().h(18).gap(7).items_center()
          .child(this.place(t, a, w, hovered))));
  }

  // Live helpers an agent started; ones with their own pane have their own row.
  helpers(t, a, all, listed) {
    return all.filter((k) => k.parent === a.address && k.state === "live" && !listed.has(k.address)).flatMap((k) => [
      subRow(`helper-${k.address}`).gap(7).text_size(12).text_color(t.muted)
        .hover((s) => s.bg(t.hover)).on_click(() => run("terminal.peek", { terminal: k.address }))
        .child(icon(k.program, 13, t.muted))
        .child(fill(k.name || k.template || k.program?.name || k.address))
        .child(this.status(t, k.status === "error" ? "blocked" : k.status === "done" ? "idle" : k.status)),
      ...this.helpers(t, k, all, listed),
    ]);
  }

  // Notes the space in use. Checked each second, so spaces only passed through don't count.
  use() {
    const list = spaces(), id = list.find((s) => s.active)?.id;
    if (!id || !window()?.active || this.recent[0] === id) return;
    this.recent = [id, ...this.recent.filter((k) => k !== id && list.some((s) => s.id === k))];
    localStorage.setItem("recent", JSON.stringify(this.recent));
  }

  sort() {
    const list = spaces();
    for (const move of moves(list.map((s) => s.id), byUse(list, this.recent))) run("space.move", move);
  }

  // Lets a held space be dropped on this one, taking its place. Spaces stay on their machine.
  dropTarget(t, s, held, el) {
    const over = this.drag?.over === s.id;
    return el.relative().id(`block-${s.id}`)
      .when(held?.id === s.id && !over, (el) => el.opacity(0.5))
      .when(Boolean(held) && held.id !== s.id && over, (el) => el.child(div().absolute().left(0).right(0).h(2).bg(t.accent)
        .when(held.index < s.index, (line) => line.bottom(0)).when(held.index > s.index, (line) => line.top(0))))
      .on_mouse_move((e, cx) => {
        if (!this.drag) return;
        const down = e.pressed_button === "left"; // else it was let go outside the sidebar
        const over = this.drag.machine === s.machine ? s.id : null;
        if (down && this.drag.over === over) return;
        this.drag = down ? { ...this.drag, over } : null;
        cx.notify();
      })
      .on_mouse_up("left", (_e, cx) => {
        // Read the drag now: a quick release can come before the last move is drawn.
        const { from, machine } = this.drag ?? {};
        this.drag = null;
        cx.notify();
        if (from && from !== s.id && machine === s.machine) run("space.move", { id: from, index: s.index });
      });
  }

  // A project with sessions is a card; one without is a single quiet line.
  space(t, s, mine, all, listed, colors) {
    const tint = this.tint(t, s, colors);
    if (!mine.length) return v_flex().flex_none().pl(9).pr(5).child(this.spaceTitle(t, s, mine, false, tint));
    const folded = this.folded.has(s.id);
    return v_flex().flex_none().my(4).p(4).pl(8).gap(1).rounded(10).border(1).border_color(t.border).bg(t.background)
      .child(this.spaceTitle(t, s, mine, folded, tint))
      .children(folded ? [] : this.sessions(t, s, mine, all, listed, tint))
      .child(div().absolute().left(3).top(7).bottom(7).w(3).rounded(1.5).bg(tint));
  }

  spaceTitle(t, s, mine, folded, tint) {
    const id = `space-${s.id}`, card = mine.length > 0, plain = this.plain.get(s.id) ?? 0;
    return h_flex().id(id).px(6).h(card ? 30 : 26).flex_none().gap(8).items_center().rounded(8).cursor_pointer()
      .when(s.active && (folded || !mine.some((a) => a.focused)), (el) => el.bg(t.selected)).hover((el) => el.bg(t.hover))
      .on_hover((on, cx) => this.hover(id, on, cx))
      .on_click(() => run("space.select", { id: s.id }))
      .on_mouse_down("left", () => { this.drag = { from: s.id, machine: s.machine, over: s.id }; })
      .on_mouse_down("right", () => openOverlay({ mod: "menu", kind: "popup", width: 200, height: 260, props: { tab: "space", target: { id: s.id } } }))
      .child(this.avatar(s, tint))
      .child(div().id(`name-${s.id}`).flex_1().min_w(0).truncate()
        .tooltip(withKeys(s.name, [`space.select:${s.index}`, "切换到这里"], ["space.next", "下一个项目"], ["space.prev", "上一个项目"]))
        .text_color(card || s.active ? t.foreground : t.muted).when(card, (el) => el.font_semibold()).child(`${s.index}. ${s.name}`))
      .when(this.hovered === id, (el) => el.child(this.small(t, `new-${s.id}`, "plus", "新标签页", () => run("tab.new", { space: s.id }))))
      // Folded, the title still says how many sessions there are and whether one needs you.
      .when(folded, (el) => el.child(note(`${mine.length} 会话`, t.dim).text_size(11.5)))
      .when(plain > 0, (el) => el.child(h_flex().id(`plain-${s.id}`).flex_none().gap(3).items_center().text_size(11.5).text_color(t.dim)
        .tooltip(`${plain} 个普通终端`).child(chrome("terminal").size(12).text_color(t.dim)).child(String(plain))))
      .when(folded && Boolean(s.status) && s.status !== "idle", (el) => el.child(this.status(t, s.status)))
      .when(card, (el) => el.child(this.small(t, `fold-${s.id}`, chevron(!folded), folded ? "展开会话" : "折叠会话", (cx) => this.toggle("folded", s.id, cx))));
  }

  sessions(t, s, mine, all, listed, tint) {
    const now = Date.now(), open = this.unfolded.has(s.id);
    const resting = mine.filter((a) => a.status === "idle" && !a.focused && !a.pinned && a.since !== null && now - a.since > RESTING);
    const shown = open ? mine : mine.filter((a) => !resting.includes(a));
    const line = () => div().h(2).rounded(1).flex_none().ml(INDENT + TEXT).mr(6).my(3).bg(tint).opacity(0.6);
    const rows = shown.flatMap((a, i) => [...(i ? [line()] : []), this.agentRow(t, a), ...this.helpers(t, a, all, listed)]);
    if (!resting.length) return rows;
    return [...rows, subRow(`rest-${s.id}`).gap(5).text_size(11.5).text_color(t.dim)
      .hover((el) => el.text_color(t.foreground)).on_click((_e, cx) => this.toggle("unfolded", s.id, cx))
      .child(open ? "收起空闲会话" : `${resting.length} 个空闲会话`).child(chrome(chevron(open)).size(11))];
  }

  machine(t, name) {
    const ready = machines().find((m) => m.name === name)?.layout === "ready", folded = this.closed.has(name);
    const add = (cx) => {
      if (folded) this.toggle("closed", name, cx);
      run("space.new", { machine: name });
    };
    return h_flex().id(`machine-${name}`).mt(10).px(8).h(26).flex_none().gap(7).items_center().rounded(7).text_size(11.5).text_color(t.dim).cursor_pointer()
      .hover((s) => s.bg(t.hover)).on_click((_e, cx) => this.toggle("closed", name, cx))
      .child(chrome("server").size(13)).child(fill(name))
      .child(ready ? this.small(t, `machine-new-${name}`, "plus", `在 ${name} 上新建项目`, add) : "未连接")
      .child(chrome(chevron(!folded)).size(11));
  }

  rail(t, list, colors) {
    return v_flex().id("rail").size_full().pt(6).gap(4).items_center().bg(t.chrome).overflow_y_scroll().children(list.map((s) =>
      h_flex().id(`rail-${s.id}`).relative().size(30).flex_none().rounded(7).items_center().justify_center().cursor_pointer().tooltip(`${s.index}. ${s.name}`)
        .when(s.active, (el) => el.bg(t.selected)).hover((el) => el.bg(t.hover)).on_click(() => run("space.select", { id: s.id }))
        .child(this.avatar(s, this.tint(t, s, colors)))
        .when(["blocked", "done", "working"].includes(s.status), (el) => el.child(div().absolute().right(2).top(2).size(7).rounded(4).bg(t[s.status])))));
  }

  render() {
    const t = theme(), list = spaces(), colors = this.colors();
    if (narrow()) return this.rail(t, list, colors);
    bindings = keys();
    const held = list.find((s) => s.id === this.drag?.from);
    const all = terminals(), every = agents(), listed = new Set(every.map((a) => a.address));
    // Terminals without an agent have no row of their own, so each project says how many it has.
    const home = new Map(list.flatMap((s) => s.tabs.map((tab) => [tab.id, s.id])));
    this.plain = new Map();
    for (const p of panes()) if (p.terminal && !listed.has(p.terminal)) this.plain.set(home.get(p.tab), (this.plain.get(home.get(p.tab)) ?? 0) + 1);
    const of = new Map(list.map((s) => [s.id, every.filter((a) => a.space === s.id)
      .sort((x, y) => y.pinned - x.pinned || (RANK[y.status] ?? 0) - (RANK[x.status] ?? 0) || (y.since ?? 0) - (x.since ?? 0))]));
    setAgentOrder(list.flatMap((s) => of.get(s.id).map((a) => a.address)));
    const names = [null, ...new Set([...machines().map((m) => m.name), ...list.map((s) => s.machine)].filter(Boolean))];
    const rows = names.flatMap((name) => {
      const mine = list.filter((s) => (s.machine ?? null) === name);
      return [...(name ? [this.machine(t, name)] : []), ...(this.closed.has(name) ? [] : mine.map((s) => this.dropTarget(t, s, held, this.space(t, s, of.get(s.id), all, listed, colors))))];
    });
    return v_flex().size_full().min_h(0).bg(t.chrome).text_size(13)
      .child(h_flex().h(34).px(10).gap(4).flex_none().items_center()
        .child(h_flex().id("search").flex_1().h(28).px(9).gap(7).items_center().rounded(7).bg(t.hover).text_size(12.5).text_color(t.dim).cursor_pointer()
          .hover((s) => s.text_color(t.foreground)).on_click(() => run("mod.open", { name: "task-picker" })).child(chrome("search").size(13)).child(fill("搜索会话和项目"))
          .children([shortcut("mod.open:task-picker")].filter(Boolean).map((key) => div().flex_none().text_size(11.5).child(key))))
        .child(this.small(t, "space-sort", "mods/worktree-side/sort.svg", "按最近使用排序：刚用过的项目排前面", () => this.sort()))
        .child(this.small(t, "space-new", "plus", "在本机新建项目", () => run("space.new", { machine: "" }))))
      .child(v_flex().id("projects").flex_1().min_h(0).px(8).pb(12).overflow_y_scrollbar().children(rows));
  }
}
