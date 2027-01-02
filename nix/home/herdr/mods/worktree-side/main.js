// Projects: every space with its agents under it. A row's second line is where the
// agent works now. That is not always its terminal's folder: an agent told to switch
// worktrees stays in the folder it started in, so resolve.py reads its session log.
// The layout's prop `part` draws the sidebar's other two blocks instead: "top", beside
// the window buttons, and "footer".

import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { agents, terminals, panes, spaces, machines, run, exec, appHome, checking, theme, shared, setShared, setAgentOrder, openOverlay, window, layout, keys, settings, props, updates } from "herdr";

const RANK = { blocked: 4, done: 3, working: 2, idle: 1 };
const RESTING = 12 * 3600000; // idle this long folds away
const ACTIVE_EVERY = 10000, ALL_EVERY = 60000;
const PALETTE = ["ansi6", "ansi3", "ansi4", "ansi5", "ansi2", "ansi1"];
// The same avatar colors as the shipped mods that draw spaces.
const MARK = { ansi6: "#22a99a", ansi3: "#e3814f", ansi4: "#5b8def", ansi5: "#8b7cf6", ansi2: "#3fae6a", ansi1: "#d9649a" };

const SLIDE_SPEED = 40, SLIDE_REST = 700; // pixels a second; ms held at each end
const SIDE = 4; // from the sidebar's edge to a row's
const EDGE = 6, MARK_SIZE = 20, GAP = 8; // a row's padding, its avatar or status, and the space after it
const TEXT = 14; // sessions start left of their project's name: in a narrow sidebar titles need the room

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
const subRow = (id) => h_flex().id(id).h(26).flex_none().pl(TEXT).pr(EDGE).items_center().rounded(8).cursor_pointer();

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}
const narrow = () => (find(layout(), "sidebar")?.size?.px ?? Infinity) < 160;
// The system's window buttons are drawn over the top block's left.
const lights = () => window()?.platform === "macos" && !window()?.fullscreen;

// To the rail (on macOS wide enough for the window buttons), or back to the width it had.
// The same shared values as workspace-chrome, so both agree when the layout changes.
function toggleSidebar() {
  const rail = narrow();
  if (!rail) setShared("sidebar.width", find(layout(), "sidebar")?.size?.px);
  setShared("sidebar.collapsed", !rail);
  run("layout.resize", { id: "sidebar", px: rail ? shared("sidebar.width") ?? 268 : window()?.platform === "macos" ? 76 : 44 });
}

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
    this.part = props()?.part;
    if (this.part) return;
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

  // In the list it holds the project's number, which is also its key; on the rail, where
  // no name follows, its first letter. Only the project in use is in full color.
  avatar(t, s, tint, text) {
    return h_flex().size(MARK_SIZE).flex_none().rounded(6).items_center().justify_center()
      .bg(s.active ? tint : tint + "30").text_color(s.active ? "#ffffff" : t.foreground)
      .text_size(11).font_semibold().child(text);
  }

  // One symbol per state, told apart by shape as well as color; a resting agent gets only the space.
  status(t, status) {
    if (status === "working") return chrome("spinner").size(14).text_color(t.working).spin(900);
    if (status === "done") return chrome("circle-check").size(14).text_color(t.done);
    const mark = h_flex().size(14).flex_none().rounded(7).items_center().justify_center();
    return status === "blocked" ? mark.bg(t.blocked).text_size(10.5).font_bold().text_color(t.chrome).child("!") : mark;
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
    const more = [`${w.linked ? "worktree" : "主目录"} ${w.path}`, `对比 ${w.base}`, w.new > 0 && `${w.new} 个新文件未跟踪`, w.others?.length > 0 && `还用过 ${w.others.join("、")}`].filter(Boolean).join("\n");
    return line.id(`place-${a.address}`).tooltip(more)
      .child(h_flex().flex_initial().min_w(0).gap(4).items_center().when(w.linked, (el) => el.text_color(t.ansi5))
        .child(chrome("git-branch").size(12)).child(this.slide("tree", hovered, w.linked ? base(w.path) : w.branch || "(detached)")))
      .when(Boolean(w.other_repo), (el) => el.child(this.slide("repo", hovered, w.other_repo)))
      .child(div().flex_1())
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
    return v_flex().id(`agent-${a.address}`).relative().pl(TEXT).pr(EDGE + 2).py(6).gap(2).flex_none().rounded(8).cursor_pointer()
      .when(a.focused, (el) => el.bg(t.selected)).hover((s) => s.bg(a.focused ? t.selected : t.hover))
      .on_hover((on, cx) => this.hoverAgent(a.address, on, cx))
      .on_click(() => run("pane.focus", { pane: a.pane }))
      // The state is the row's frame, so the title has its line to itself. Only a session that
      // needs you moves: several work at once, and then nothing would stand out.
      .when(a.status === "blocked" || a.status === "done", (el) => {
        const frame = div().absolute().left(0).right(0).top(0).bottom(0).rounded(8).border(1.5).border_color(t[a.status]);
        return el.child(a.status === "blocked" ? frame.loop("opacity", { from: 0.25, to: 1, period: 1400 }) : frame.opacity(0.6));
      })
      .child(h_flex().h(19).items_center()
        .child(div().id(`title-${a.address}`).flex_1().min_w(0).text_color(quiet ? t.muted : t.foreground)
          .tooltip(withKeys(`${a.program.name}：${name}`, ["agent.next", "下一个会话"], ["agent.prev", "上一个会话"])).child(this.slide("title", hovered, name))))
      // Under the pointer the pin takes the time's place, which is as wide as either, so nothing moves.
      .child(h_flex().h(18).gap(7).items_center()
        .child(this.place(t, a, w, hovered))
        .when(a.status === "working", (el) => el.child(chrome("spinner").size(11).text_color(t.working).spin(900)))
        .child(h_flex().min_w(24).flex_none().gap(2).items_center().justify_end()
          .when(a.pinned || hovered, (el) => el.child(this.small(t, `pin-${a.address}`, a.pinned && hovered ? "pin-off" : "pin", a.pinned ? "取消置顶" : "置顶",
            () => run("terminal.pin", { terminal: a.address, pinned: !a.pinned }))))
          .when(a.since !== null && !hovered, (el) => el.child(note(duration(Date.now() - a.since), t.dim).text_size(11)))));
  }

  // Live helpers an agent started; ones with their own pane have their own row.
  helpers(t, a, all, listed) {
    return all.filter((k) => k.parent === a.address && k.state === "live" && !listed.has(k.address)).flatMap((k) => [
      subRow(`helper-${k.address}`).gap(7).text_size(12).text_color(t.muted)
        .hover((s) => s.bg(t.hover)).on_click(() => run("terminal.peek", { terminal: k.address }))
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

  // A project with sessions in view is set apart by room around it; others are single lines.
  space(t, s, mine, all, listed, colors) {
    const folded = this.folded.has(s.id), open = mine.length > 0 && !folded;
    return v_flex().flex_none().gap(2).when(open, (el) => el.pt(4).pb(10))
      .child(this.spaceTitle(t, s, mine, folded, this.tint(t, s, colors)))
      .children(open ? this.sessions(t, s, mine, all, listed) : []);
  }

  spaceTitle(t, s, mine, folded, tint) {
    const id = `space-${s.id}`, busy = mine.length > 0, plain = this.plain.get(s.id) ?? 0, hovered = this.hovered === id;
    return h_flex().id(id).px(EDGE).h(30).flex_none().gap(GAP).items_center().rounded(8).cursor_pointer()
      .when(s.active && (folded || !mine.some((a) => a.focused)), (el) => el.bg(t.selected)).hover((el) => el.bg(t.hover))
      .on_hover((on, cx) => this.hover(id, on, cx))
      .on_click(() => run("space.select", { id: s.id }))
      .on_mouse_down("left", () => { this.drag = { from: s.id, machine: s.machine, over: s.id }; })
      .on_mouse_down("right", () => openOverlay({ mod: "menu", kind: "popup", width: 200, height: 260, props: { tab: "space", target: { id: s.id } } }))
      .child(this.avatar(t, s, tint, String(s.index)))
      .child(div().id(`name-${s.id}`).flex_1().min_w(0).truncate()
        .tooltip(withKeys(s.name, [`space.select:${s.index}`, "切换到这里"], ["space.next", "下一个项目"], ["space.prev", "上一个项目"]))
        .text_color(busy || s.active ? t.foreground : t.muted).when(busy, (el) => el.font_semibold()).child(s.name))
      // Folded, the title still says how many sessions there are and whether one needs you.
      .when(folded && busy, (el) => el.child(note(`${mine.length} 会话`, t.dim).text_size(11.5)))
      // The buttons take the count's place, so the name keeps its room.
      .when(plain > 0 && !hovered, (el) => el.child(h_flex().id(`plain-${s.id}`).flex_none().gap(3).items_center().text_size(11.5).text_color(t.dim)
        .tooltip(`${plain} 个普通终端`).child(chrome("terminal").size(12).text_color(t.dim)).child(String(plain))))
      .when(folded && Boolean(s.status) && s.status !== "idle", (el) => el.child(this.status(t, s.status)))
      .when(hovered, (el) => el.child(this.small(t, `new-${s.id}`, "plus", "新标签页", () => run("tab.new", { space: s.id }))))
      .when(busy && (hovered || folded), (el) => el.child(this.small(t, `fold-${s.id}`, chevron(!folded), folded ? "展开会话" : "折叠会话", (cx) => this.toggle("folded", s.id, cx))));
  }

  sessions(t, s, mine, all, listed) {
    const now = Date.now(), open = this.unfolded.has(s.id);
    const resting = mine.filter((a) => a.status === "idle" && !a.focused && !a.pinned && a.since !== null && now - a.since > RESTING);
    const shown = open ? mine : mine.filter((a) => !resting.includes(a));
    const rows = shown.flatMap((a) => [this.agentRow(t, a), ...this.helpers(t, a, all, listed)]);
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
    return h_flex().id(`machine-${name}`).mt(12).px(EDGE).h(28).flex_none().gap(7).items_center().rounded(7).text_size(11.5).text_color(t.dim).cursor_pointer()
      .hover((s) => s.bg(t.hover)).on_click((_e, cx) => this.toggle("closed", name, cx))
      .child(h_flex().w(MARK_SIZE).flex_none().justify_center().child(chrome("server").size(13))).child(fill(name))
      .child(ready ? this.small(t, `machine-new-${name}`, "plus", `在 ${name} 上新建项目`, add) : "未连接")
      .child(chrome(chevron(!folded)).size(11));
  }

  rail(t, list, colors) {
    return v_flex().id("rail").size_full().pt(6).gap(4).items_center().bg(t.chrome).overflow_y_scroll().children(list.map((s) =>
      h_flex().id(`rail-${s.id}`).relative().size(30).flex_none().rounded(7).items_center().justify_center().cursor_pointer().tooltip(`${s.index}. ${s.name}`)
        .when(s.active, (el) => el.bg(t.selected)).hover((el) => el.bg(t.hover)).on_click(() => run("space.select", { id: s.id }))
        .child(this.avatar(t, s, this.tint(t, s, colors), [...s.name][0]?.toUpperCase() ?? "?"))
        .when(["blocked", "done", "working"].includes(s.status), (el) => el.child(div().absolute().right(1).top(1).size(8).rounded(4).border(1).border_color(t.chrome).bg(t[s.status])))));
  }

  // A bar's button: bigger than the ones in rows, and not a place to drag the window by.
  tool(t, id, name, tip, action) {
    return h_flex().id(id).relative().size(26).flex_none().items_center().justify_center().rounded(7).text_color(t.muted).cursor_pointer().tooltip(tip)
      .hover((s) => s.bg(t.hover).text_color(t.foreground))
      .on_mouse_down("left", (_e, cx) => cx.stop_propagation()).on_click(action).child(chrome(name).size(15));
  }

  sidebarButton(t) {
    return this.tool(t, "sidebar-toggle", "sidebar", narrow() ? "展开侧栏" : "收起侧栏", toggleSidebar);
  }

  top(t) {
    const bar = h_flex().size_full().gap(2).items_center().bg(t.chrome);
    // On the macOS rail the window buttons fill this row, so the footer has the toggle.
    if (narrow()) return bar.justify_center().children(lights() ? [] : [this.sidebarButton(t)]);
    return bar.px(SIDE).justify_end()
      .child(this.tool(t, "space-new", "plus", "在本机新建项目", () => run("space.new", { machine: "" })))
      .child(this.sidebarButton(t));
  }

  footer(t) {
    const { app, mode } = updates();
    const update = Boolean(app.ready || (app.available && !(mode === "auto" && app.downloading)));
    const gear = this.tool(t, "settings", "settings", withKeys(update ? "设置，有新版本" : "设置", ["app.settings", "打开"]), () => run("app.settings"))
      .when(update, (el) => el.child(div().absolute().top(4).right(4).size(6).rounded(3).bg(t.accent)));
    const bar = h_flex().size_full().gap(2).items_center().bg(t.chrome);
    if (narrow()) return bar.justify_center().child(gear).children(lights() ? [this.sidebarButton(t)] : []);
    const all = agents(), needs = all.filter((a) => a.status === "blocked").length;
    return bar.px(SIDE).child(gear)
      .child(h_flex().flex_1().min_w(0).px(4).gap(6).text_size(11.5).text_color(t.dim).child(note(`${all.length} 会话`, t.dim))
        .when(needs > 0, (el) => el.child(h_flex().id("needs").flex_none().gap(4).items_center().tooltip(`${needs} 个会话等你处理`)
          .child(this.status(t, "blocked")).child(note(String(needs), t.blocked)))))
      .child(this.tool(t, "palette", "layers", withKeys("命令面板", ["app.palette", "打开"]), () => run("app.palette")))
      .child(this.tool(t, "machine-add", "server", "添加机器", () => run("mod.open", { name: "machine-add" })));
  }

  render() {
    const t = theme();
    if (this.part) {
      bindings = keys();
      return this.part === "top" ? this.top(t) : this.footer(t);
    }
    const list = spaces(), colors = this.colors();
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
      .child(h_flex().px(SIDE).pb(8).gap(2).flex_none().items_center()
        .child(h_flex().id("search").flex_1().min_w(0).h(30).px(EDGE).gap(GAP).items_center().rounded(7).bg(t.hover).text_size(12.5).text_color(t.dim).cursor_pointer()
          .hover((s) => s.text_color(t.foreground)).on_click(() => run("mod.open", { name: "task-picker" })).child(h_flex().w(MARK_SIZE).flex_none().justify_center().child(chrome("search").size(13))).child(fill("搜索会话和项目"))
          .children([shortcut("mod.open:task-picker")].filter(Boolean).map((key) => div().flex_none().text_size(11.5).child(key))))
        // Here, not in the top block: each block has its own localStorage, and the list keeps what was used last.
        .child(this.tool(t, "space-sort", "mods/worktree-side/sort.svg", "按最近使用排序：刚用过的项目排前面", () => this.sort())))
      .child(v_flex().id("projects").flex_1().min_h(0).px(SIDE).pb(12).overflow_y_scrollbar().children(rows));
  }
}
