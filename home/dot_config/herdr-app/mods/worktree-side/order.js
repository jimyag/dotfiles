// The order of spaces, without any drawing.

// Space ids, last used first (recent: ids in that order). Each machine keeps its own
// places in the list, and spaces not used yet follow in the order they had.
export function byUse(spaces, recent) {
  const rank = (s) => (recent.includes(s.id) ? recent.indexOf(s.id) : recent.length);
  const sorted = [...spaces].sort((a, b) => rank(a) - rank(b));
  return spaces.map((s) => sorted.splice(sorted.findIndex((k) => k.machine === s.machine), 1)[0].id);
}

// The space.move calls that turn one order into the other; each counts on those before it.
export function moves(from, to) {
  const order = [...from], calls = [];
  to.forEach((id, i) => {
    if (order[i] === id) return;
    order.splice(order.indexOf(id), 1);
    order.splice(i, 0, id);
    calls.push({ id, index: i + 1 });
  });
  return calls;
}
