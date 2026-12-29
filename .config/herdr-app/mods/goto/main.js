// Go to a space or an agent, with keys like the Herdr TUI's prefix-g view.
// Lists every space and its agents with their states.
//   b / d / w / i   go to the next agent that needs you / is done / working / idle
//   j / k           move (also ↑/↓ and ctrl+n / ctrl+p), Enter goes
//   /               search by space, agent, program or tab; Esc goes back to keys
//   Esc             close
// The state keys start after the focused agent, so pressing ctrl+g d again
// goes to the next done agent.

import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex, InputState, Input } from "gpui-base";
import { agents, spaces, run, theme, props, closeOverlay } from "herdr";

const STATE_KEYS = { b: "blocked", d: "done", w: "working", i: "idle" };
const LABEL = { blocked: "needs you", done: "done", working: "working", idle: "idle" };
const VISIBLE_ROWS = 14;

export default class Goto extends View {
  init(_props, cx) {
    this.handle = cx.focus_handle();
    this.searching = false;
    this.filter = "";
    this.at = null;
    this.top = 0;
    this.input = InputState.new({ placeholder: "Search spaces and agents…" });
    this.input.on("change", (_e, cx) => {
      this.filter = this.input.value();
      this.at = 0;
      cx.notify();
    });
    this.input.on("submit", (_e, cx) => this.go(this.pickable()[this.at]));
    this.handle.focus();
    // The popup can mount after init: take the keyboard again once it is shown.
    cx.timer.after(150, () => { if (!this.searching) this.handle.focus(); });
  }

  close() {
    closeOverlay(props().overlay);
  }

  rows() {
    const f = this.filter.toLowerCase();
    const all = agents();
    const out = [];
    for (const s of spaces()) {
      const mine = all.filter((a) => a.space === s.id);
      const match = (a) =>
        !f || [s.name, a.pane_name ?? "", a.title, a.program?.name ?? "", a.tab_name].join(" ").toLowerCase().includes(f);
      const shown = mine.filter(match);
      if (f && !shown.length && !s.name.toLowerCase().includes(f)) continue;
      out.push({ kind: "space", s });
      for (const a of shown) out.push({ kind: "agent", a, s });
    }
    return out;
  }

  pickable() {
    return this.rows();
  }

  go(r) {
    if (!r) return;
    this.close();
    if (r.kind === "agent") run("agent.focus", { terminal: r.a.address });
    else run("space.select", { id: r.s.id });
  }

  // The next agent in `status` after the focused one, in list order, wrapping.
  jump(status) {
    const list = agents();
    const from = Math.max(-1, list.findIndex((a) => a.focused));
    for (let n = 1; n <= list.length; n++) {
      const a = list[(from + n) % list.length];
      if (a.status === status) {
        this.close();
        run("agent.focus", { terminal: a.address });
        return true;
      }
    }
    return false;
  }

  startSearch(cx) {
    this.searching = true;
    this.input.focus();
    cx.notify();
  }

  stopSearch(cx) {
    this.searching = false;
    this.filter = "";
    this.input.set_value("");
    this.at = 0;
    this.handle.focus();
    cx.notify();
  }

  glyph(t, st) {
    if (st === "working") return svg("mods/workspace-chrome/spinner.svg").size(12).flex_none().text_color(t.working).spin(900);
    return div().w(12).flex_none().text_color(t[st] ?? t.dim).child(st === "idle" ? "○" : st ? "●" : "·");
  }

  render() {
    const t = theme();
    const rows = this.pickable();
    if (this.at === null) this.at = Math.max(0, rows.findIndex((r) => r.kind === "agent" && r.a.focused));
    this.at = Math.max(0, Math.min(this.at, rows.length - 1));
    if (this.at < this.top) this.top = this.at;
    if (this.at >= this.top + VISIBLE_ROWS) this.top = this.at - VISIBLE_ROWS + 1;
    this.top = Math.max(0, Math.min(this.top, Math.max(0, rows.length - VISIBLE_ROWS)));
    const sel = rows[this.at];

    const counts = { blocked: 0, done: 0, working: 0, idle: 0 };
    for (const a of agents()) if (a.status in counts) counts[a.status]++;

    const row = (r, i) => {
      const on = r === sel;
      const base = h_flex()
        .id(`goto-${i}`)
        .mx(4)
        .px(10)
        .h(30)
        .flex_none()
        .rounded(7)
        .gap(10)
        .items_center()
        .cursor_pointer()
        .when(on, (el) => el.bg(t.hover))
        .hover((s) => s.bg(t.hover))
        .on_click(() => this.go(r));
      if (r.kind === "space") {
        return base
          .child(div().w(12).flex_none().text_color(t[r.s.status] ?? t.dim).child(r.s.active ? "▸" : "◆"))
          .child(div().flex_1().truncate().font_semibold().text_color(t.foreground).child(r.s.name))
          .child(div().text_size(11).text_color(t.dim).child(r.s.branch ?? ""));
      }
      const a = r.a;
      return base
        .pl(30)
        .child(this.glyph(t, a.status))
        .child(div().flex_1().truncate().text_color(t.foreground).when(a.focused, (d) => d.font_semibold()).child(a.pane_name ?? a.title ?? a.program?.name ?? "agent"))
        .child(div().text_size(11).text_color(t[a.status] ?? t.dim).child(LABEL[a.status] ?? ""))
        .child(div().text_size(11).text_color(t.dim).child(`${a.program?.name ?? "agent"} · tab ${a.tab_name}`));
    };

    const hint = (key, text, color) =>
      h_flex().gap(4).items_center()
        .child(div().px(5).rounded(4).bg(t.hover).text_color(t.foreground).child(key))
        .child(div().text_color(color ?? t.dim).child(text));

    return v_flex()
      .id("goto")
      .track_focus(this.handle)
      .w_full()
      .min_h(0)
      .p(18)
      .gap(10)
      .bg(t.popover)
      .text_size(13)
      .on_key_down((e, cx) => {
        const k = e.key;
        const ctrl = e.modifiers.control;
        const n = rows.length;
        if (k === "escape") {
          if (this.searching) this.stopSearch(cx);
          else this.close();
          cx.stop_propagation();
          return;
        }
        if (k === "down" || (k === "n" && ctrl)) this.at = (this.at + 1) % n;
        else if (k === "up" || (k === "p" && ctrl)) this.at = (this.at + n - 1) % n;
        else if (this.searching) return; // letters go to the search field
        else if (k === "j") this.at = (this.at + 1) % n;
        else if (k === "k") this.at = (this.at + n - 1) % n;
        else if (k === "enter") return this.go(sel);
        else if (k === "/") return (cx.stop_propagation(), this.startSearch(cx));
        else if (STATE_KEYS[k] && !ctrl) {
          if (!this.jump(STATE_KEYS[k])) {
            this.flash = `No agent is ${LABEL[STATE_KEYS[k]]}`;
            cx.notify();
          }
        } else return;
        cx.stop_propagation();
        cx.notify();
      })
      .child(
        h_flex().items_center()
          .child(div().flex_1().text_size(15).font_semibold().text_color(t.foreground).child("Go to…"))
          .child(div().id("goto-esc").px(6).py(2).rounded(5).text_size(11).text_color(t.dim).cursor_pointer()
            .hover((s) => s.bg(t.hover).text_color(t.foreground)).on_click(() => this.close()).child("Esc")),
      )
      .when(this.searching, (el) =>
        el.child(
          h_flex().h(36).flex_none().px(10).gap(8).items_center().rounded(9).border_1().border_color(t.accent).bg(t.background)
            .child(svg("mods/workspace-chrome/search.svg").size(15).text_color(t.dim))
            .child(Input.new(this.input).flex_1().h_full().text_size(12.8).text_color(t.foreground)),
        ))
      .child(
        h_flex().flex_wrap().gap(12).text_size(11)
          .child(hint("b", `needs you ${counts.blocked}`, counts.blocked ? t.blocked : null))
          .child(hint("d", `done ${counts.done}`, counts.done ? t.done : null))
          .child(hint("w", `working ${counts.working}`, counts.working ? t.working : null))
          .child(hint("i", `idle ${counts.idle}`))
          .child(hint("/", "search"))
          .child(hint("j/k", "move"))
          .child(hint("⏎", "go")),
      )
      .when(!!this.flash, (el) => el.child(div().text_size(11).text_color(t.muted).child(this.flash)))
      .child(
        v_flex()
          .id("goto-list")
          .min_h(0)
          .gap(2)
          .children(rows.slice(this.top, this.top + VISIBLE_ROWS).map((r, i) => row(r, this.top + i)))
          .when(!rows.length, (el) => el.child(div().px(14).py(8).text_color(t.dim).child("Nothing matches."))),
      )
      .when(rows.length > VISIBLE_ROWS, (el) =>
        el.child(div().text_size(11).text_color(t.dim).child(`${this.top + 1}–${Math.min(rows.length, this.top + VISIBLE_ROWS)} of ${rows.length}`)));
  }
}
