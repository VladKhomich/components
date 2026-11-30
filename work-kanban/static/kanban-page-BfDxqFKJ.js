import { u as vn, a as zn, b as Nn, P as Vn } from "./wc-runtime-CwXakTlw.js";
import { defineComponent as ze, openBlock as m, createElementBlock as T, createElementVNode as ee, createVNode as K, unref as s, toDisplayString as ye, renderSlot as Tt, createTextVNode as nt, createCommentVNode as H, createBlock as G, createSlots as bn, withCtx as qe, normalizeClass as Xe, shallowRef as ue, ref as z, onScopeDispose as it, shallowReactive as jn, watch as se, inject as Wn, provide as Dn, resolveDynamicComponent as mn, Fragment as Ie, renderList as Ne, computed as X, onErrorCaptured as Un, mergeProps as pn, h as Wt, nextTick as He, useId as Et, onMounted as Hn, Teleport as Ft, normalizeStyle as ut, isMemoSame as Kn, withDirectives as vt, vShow as gt, withModifiers as ft, defineAsyncComponent as Qe, onDeactivated as Jn, onActivated as Gn, KeepAlive as _t } from "vue";
import { api as hn, on as Dt, loadByTagName as gn } from "@wippy-fe/proxy";
import { Icon as Oe } from "@iconify/vue";
import Be from "primevue/button";
import wt from "primevue/select";
import ot from "primevue/skeleton";
import Yn from "primevue/menu";
import Xn from "primevue/popover";
import Zn from "primevue/tab";
import Qn from "primevue/tablist";
import ea from "primevue/tabs";
const ta = { class: "kx-empty" }, na = { class: "kx-empty-ico" }, aa = { class: "kx-empty-title" }, ia = {
  key: 0,
  class: "kx-empty-sub"
}, qt = /* @__PURE__ */ ze({
  __name: "EmptyState",
  props: {
    icon: {},
    title: {},
    hint: {},
    cta: {},
    ctaIcon: {}
  },
  emits: ["cta"],
  setup(e) {
    return (t, a) => (m(), T("div", ta, [
      ee("div", na, [
        K(s(Oe), {
          icon: e.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      ee("div", aa, ye(e.title), 1),
      e.hint || t.$slots.hint ? (m(), T("p", ia, [
        Tt(t.$slots, "hint", {}, () => [
          nt(ye(e.hint), 1)
        ])
      ])) : H("", !0),
      e.cta ? (m(), G(s(Be), {
        key: 1,
        label: e.cta,
        onClick: a[0] || (a[0] = (n) => t.$emit("cta"))
      }, bn({ _: 2 }, [
        e.ctaIcon ? {
          name: "icon",
          fn: qe(({ class: n }) => [
            K(s(Oe), {
              icon: e.ctaIcon,
              class: Xe(n),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : H("", !0)
    ]));
  }
}), ct = "/api/v1/work", oa = "kickside.work.kanban:pack", sa = "kickside.work.kanban:board_app", ra = "kickside.work.search:plugin";
class Ue extends Error {
  constructor(t, a) {
    super(a === 403 ? "You do not have access to do that." : a === 404 ? "That board or issue is no longer available." : a ? "Work could not complete the request. Try again." : "Could not reach Work. Check your connection and try again."), this.status = a, this.name = "WorkError", this.code = t?.code ?? t?.details?.code ?? t?.kind, this.retryable = t?.retryable ?? t?.details?.retryable ?? (a === void 0 || a >= 500);
  }
  code;
  retryable;
}
function rt(e) {
  return e instanceof Ue && [401, 403, 404].includes(e.status ?? 0);
}
function zo(e, t, a, n) {
  const o = t.trim();
  return {
    title: e.trim(),
    pack: oa,
    version: a,
    starter: !1,
    idempotency_key: n,
    ...o ? { declaration: { key_prefix: o } } : {}
  };
}
function la(e) {
  async function t(n, o, i) {
    let c;
    try {
      c = await e(i === void 0 ? { method: n, url: o } : { method: n, url: o, data: i });
    } catch (b) {
      const p = b?.response;
      throw new Ue(p?.data, p?.status);
    }
    const l = c.data;
    if (l?.success !== !0 || l.data === void 0) throw new Ue(l, 200);
    return l.data;
  }
  function a(n, o, i = {}) {
    return t("post", `${ct}/boards/${encodeURIComponent(n)}/${o}`, i);
  }
  return {
    boards(n) {
      const o = `ui_app=${encodeURIComponent(sa)}&include_counts=false&limit=50`, i = n === void 0 ? "" : "&after=" + encodeURIComponent(n);
      return t("get", `${ct}/boards?${o}${i}`);
    },
    packs: () => t("get", `${ct}/packs`),
    createBoard: (n) => t("post", `${ct}/boards`, n),
    schema: (n) => a(n, "get_schema", { include_extensions: !0 }),
    boardRead: a,
    runView: (n, o) => t("post", `${ct}/views/${encodeURIComponent(n)}/run`, o)
  };
}
const Ut = {
  board_creation_denied: "Creating a board requires Work administration.",
  key_prefix_taken: "That key prefix is in use. Choose another prefix.",
  gate_release_required: "This issue stays in review until the required approvals and conditions are met.",
  conflict: "This issue changed while you were working. Review the latest version and try again.",
  version_conflict: "This issue changed while you were working. Review the latest version and try again.",
  when_failed: "This issue does not meet the conditions for that move.",
  permission_denied: "You do not have permission to make this change.",
  not_found: "That work item is no longer available.",
  plugin_projection_gap: "Work is updating this view. Try refreshing in a moment."
};
function lt(e) {
  const t = e instanceof Ue ? e.code : void 0, a = t && /^[a-zA-Z0-9_]+$/.test(t) ? t : void 0;
  return {
    message: (a && Object.hasOwn(Ut, a) ? Ut[a] : void 0) || e instanceof Error && e.message || "Could not complete this action. Try again.",
    code: a
  };
}
function zt() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
function st(e) {
  if (Array.isArray(e)) return e;
  if (e === void 0 || Object.keys(e).length === 0) return [];
  throw new Error("Work returned an invalid collection.");
}
function No(e, t, a) {
  const n = ue([]), o = ue(), i = ue(), c = z(!1), l = z(!1), b = z(!1), p = zt();
  let u = !1;
  function d() {
    p(), n.value = [], o.value = void 0, i.value = void 0, c.value = !1, l.value = !1, b.value = !1;
  }
  async function L(_ = !1) {
    const Z = _ ? o.value : void 0;
    if (_ && (b.value || Z === void 0)) return;
    const B = p();
    u = _, b.value = !0, i.value = void 0;
    try {
      const C = await e(Z);
      if (!B()) return;
      const w = new Map((_ ? n.value : []).map((F) => [t(F), F]));
      for (const F of st(C.rows)) w.set(t(F), F);
      n.value = Array.from(w.values()), o.value = C.after, l.value = C.incomplete === !0, c.value = !0;
    } catch (C) {
      if (!B()) return;
      rt(C) && (n.value = [], o.value = void 0, c.value = !1, l.value = !1, a?.(C)), i.value = C;
    } finally {
      B() && (b.value = !1);
    }
  }
  return it(d), { rows: n, after: o, error: i, pending: b, loaded: c, incomplete: l, reset: d, load: L, retry: () => L(u) };
}
const Vo = 20, jo = ["description", "acceptance_criteria"], yn = ["title", "name", "description", "assignee", "priority", "story_points", "due_date"];
function Wo(e) {
  return e.compiled;
}
function ua(e) {
  const t = e.values.title ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function Do(e, t) {
  const a = e.processes.find((o) => o.id === e.item_types.find((i) => i.id === t.type)?.process), n = (o) => a?.states.find((i) => i.id === o)?.name ?? o.replaceAll("_", " ");
  return typeof t.state == "string" ? n(t.state) : Object.values(t.state).map(n).join(", ");
}
function ca(e, t, a = []) {
  const n = new Map(e.fields.map((i) => [i.code, i])), o = /* @__PURE__ */ new Set([...a, ...yn, ...t?.fields ?? []]);
  return Array.from(o).flatMap((i) => {
    const c = n.get(i);
    return c && t?.fields.includes(i) ? [c] : [];
  });
}
function Uo(e, t) {
  const a = e.item_types.find((i) => i.id === t.type), o = e.processes.find((i) => i.id === a?.process)?.states.find((i) => i.id === t.state)?.require;
  return ca(e, a, o).filter((i) => Object.hasOwn(t.value_states, i.code));
}
function Ho(e) {
  return yn.includes(e.code);
}
function Pt(e) {
  return e != null && e !== "" && (!Array.isArray(e) || e.length > 0);
}
function Ko(e, t, a, n) {
  const o = t.access.write && st(t.transitions).find((p) => p.id === a && p.region === n);
  if (!o) return;
  const i = e.item_types.find((p) => p.id === t.item.type), l = e.processes.find((p) => p.id === i?.process)?.states.find((p) => p.id === o.to), b = new Set([...st(o.require), ...l?.require ?? []].filter((p) => !Pt(t.item.values[p])));
  return e.fields.filter((p) => b.has(p.code) && t.field_edit?.[p.code] !== "field_denied" && (t.field_edit?.[p.code] === "editable" || p.transition_only));
}
function da(e, t) {
  if (t === "gate" && e.id !== "reject") return "Finish the required review before moving this issue.";
  if (t === "parallel") return "Complete the required workflow branches before moving this issue.";
  const a = e.when;
  if (a?.rel === "blocks" && a.dir === "inward" && a.where?.field === "category" && a.where.op === "nin" && a.where.value?.length === 2 && a.where.value.includes("completed") && a.where.value.includes("canceled")) {
    if (a.q === "some") return "Link an open blocker to use this transition.";
    if (a.q === "none") return "Resolve or remove open blockers before using this transition.";
  }
  return "The current workflow rules or destination capacity block this transition.";
}
function Jo(e, t) {
  if (!t.access.write) return [];
  const { type: a, state: n } = t.item, o = e.processes.find((u) => u.id === e.item_types.find((d) => d.id === a)?.process), i = st(o?.transitions), c = st(t.transitions).filter((u) => !i.some((d) => d.id === u.id && d.preparer)), l = c.map((u) => ({ edge: u }));
  if (!o) return l;
  const b = new Set(o.states.flatMap(({ run: u }) => [u?.on_pass, u?.on_fail, u?.on_cancel, u?.on_exhausted])), p = typeof n == "string" ? [[void 0, n]] : Object.entries(n);
  for (const [u, d] of p) {
    const L = o.states.find((_) => _.id === d)?.kind;
    for (const _ of i)
      _.preparer || _.people === !1 || _.people !== !0 && (_.auto || b.has(_.id)) || !_.any && !st(_.from).includes(d) || c.some((B) => B.id === _.id && B.region === u) || l.push({ edge: { ..._, region: u }, reason: da(_, L) });
  }
  return l;
}
function Go(e, t, a) {
  const n = {}, o = [];
  for (const i of a) {
    const c = t[i];
    JSON.stringify(c) !== JSON.stringify(e[i]) && (Pt(c) ? n[i] = c : Pt(e[i]) && o.push(i));
  }
  return { ...Object.keys(n).length ? { values: n } : {}, ...o.length ? { clear: o } : {} };
}
class kn extends Ue {
  constructor(t, a) {
    super({ code: t?.code ?? a, retryable: !1 }, 200), this.finding = t;
  }
}
function fa(e) {
  const t = e.outcomes.find((a) => a.rolled_back || !["applied", "unchanged"].includes(a.status));
  if (t || !e.applied && !e.outcomes.length) {
    const a = e.outcomes.find((n) => n.findings?.length && !n.rolled_back) ?? t;
    throw new kn(a?.findings?.[0], a?.status);
  }
  return e;
}
const Ht = {
  required_field: "Fill in the required field to continue.",
  field_required: "Fill in the required field to continue.",
  when_failed: "This issue does not meet the conditions for that move.",
  gate_release_required: "Finish the required review before moving this issue.",
  wip_limit: "The destination is at capacity. Move an issue out before trying again.",
  wip_limit_exceeded: "The destination is at capacity. Move an issue out before trying again.",
  item_not_found: "This issue is no longer available.",
  parent_required: "Select a parent issue to continue.",
  parent_type: "Select a parent of an eligible issue type.",
  parent_trashed: "Select a parent that is still on the board.",
  version_mismatch: "This issue changed while you were editing. Review the current issue before saving again."
};
function Yo(e, t) {
  const a = lt(e), n = a.code, o = e instanceof kn && t?.fields.find((c) => c.code === e.finding?.field), i = n && Object.hasOwn(Ht, n) ? Ht[n] : a.message;
  return { code: n, message: o ? `${o.title}. ${i}` : i };
}
class Xo {
  constructor(t, a = () => crypto.randomUUID()) {
    this.send = t, this.key = a;
  }
  pending;
  get uncertain() {
    return this.pending !== void 0;
  }
  async submit(t) {
    const a = this.pending ?? Object.freeze({ ...JSON.parse(JSON.stringify(t)), key: this.key() });
    this.pending = a;
    try {
      const n = await this.send(a);
      return this.pending = void 0, n;
    } catch (n) {
      throw n instanceof Ue && n.retryable || (this.pending = void 0), n;
    }
  }
}
function va(e) {
  if (e && typeof e == "object" && "kind" in e && "id" in e) return e;
}
function Kt(e) {
  const t = typeof e == "string" ? { kind: "user", id: e } : va(e);
  if (t?.id && (t.kind === "user" || t.kind === "group")) return { type: t.kind, id: t.id };
}
function ba(e) {
  const t = jn(/* @__PURE__ */ new Map()), a = (o) => o.type + ":" + o.id, n = /* @__PURE__ */ new Set();
  return se(e, async (o) => {
    const i = /* @__PURE__ */ new Map();
    for (const l of o.flatMap((b) => Array.isArray(b) ? b : [b])) {
      const b = Kt(l);
      b && !t.has(a(b)) && !n.has(a(b)) && i.set(a(b), b);
    }
    const c = Array.from(i.keys());
    for (const l of c) n.add(l);
    for (let l = 0; l < c.length; l += 50) {
      const b = c.slice(l, l + 50);
      try {
        const { data: p } = await hn.post("/api/v1/principals/resolve", { refs: b.map((u) => i.get(u)) });
        if (!p?.success || !Array.isArray(p.principals)) continue;
        for (const u of p.principals)
          b.includes(a(u)) && u.label && u.label !== u.id && t.set(a(u), u.label);
      } catch {
      } finally {
        for (const p of b) n.delete(p);
      }
    }
  }, { immediate: !0 }), (o) => {
    const i = Kt(o);
    return i ? t.get(a(i)) : void 0;
  };
}
const wn = Symbol("kanban-markdown");
function ma(e) {
  Dn(wn, e);
}
function Zo() {
  const e = Wn(wn);
  if (!e) throw new Error("Markdown content renders inside the Kanban page.");
  return e;
}
function pa(e, t, a, n = !1, o) {
  return e.boardRead(t, "get", {
    item: { id: a },
    ...n ? { include: ["transitions"] } : {},
    ...o === void 0 ? {} : { min_seq: o }
  });
}
async function Qo(e, t, a) {
  return ha(await e.boardRead(t, "query", a));
}
function ha(e, t = !1) {
  if (e.reindexing || e.incomplete && !t) throw new Ue({ code: "work_read_incomplete" }, 503);
  return { rows: e.items, after: e.after, incomplete: e.incomplete };
}
function es(e, t, a) {
  return e.boardRead(t, "apply", { ...a, mode: "atomic" }).then(fa);
}
function xn(e) {
  let t, a = !1, n = !1, o = !1, i = !1, c = -1 / 0, l;
  function b() {
    i || o || !n || l !== void 0 || (l = setTimeout(async () => {
      l = void 0, n = !1, o = !0, c = Date.now();
      const d = { minSeq: t, revalidate: a };
      a = !1;
      try {
        await e(d);
      } finally {
        o = !1, b();
      }
    }, Math.max(0, 1e3 - (Date.now() - c))));
  }
  function p(d, L = !1) {
    d !== void 0 && (!Number.isSafeInteger(d) || d < 0) || !L && d !== void 0 && t !== void 0 && d <= t || (a ||= L, d !== void 0 && (t = Math.max(t ?? 0, d)), n = !0, b());
  }
  function u() {
    i = !0, clearTimeout(l);
  }
  return { invalidate: p, stop: u };
}
function Sn(e, t) {
  const a = () => t.invalidate(void 0, !0), n = Dt("component." + e, a), o = Dt("@reconnect", a);
  return () => {
    n(), o();
  };
}
const ga = {
  key: 1,
  class: "kanban-plugin-state",
  role: "status"
}, ya = {
  key: 2,
  class: "kanban-plugin-state",
  role: "status"
}, ka = /* @__PURE__ */ ze({
  __name: "BoardPanel",
  props: {
    placement: {},
    board: {},
    sequence: {}
  },
  emits: ["open", "changed"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = z(), i = z(!1), c = z(!1);
    se(() => a.placement.tag, async (p, u, d) => {
      let L = !0;
      if (d(() => {
        L = !1;
      }), o.value = void 0, c.value = !1, i.value = !!p, !!p)
        try {
          await gn(p), L && (o.value = p);
        } catch {
          L && (c.value = !0);
        } finally {
          L && (i.value = !1);
        }
    }, { immediate: !0 });
    function l(p) {
      typeof p.detail?.itemId == "string" && p.detail.itemId && n("open", p.detail.itemId);
    }
    function b(p) {
      const u = p.detail?.seq;
      n("changed", typeof u == "number" && Number.isSafeInteger(u) && u >= 0 ? u : void 0);
    }
    return (p, u) => o.value && !c.value ? (m(), G(mn(o.value), {
      key: 0,
      "^board-id": e.board.board_id,
      "^can-write": String(e.board.access.write),
      "^sequence": e.sequence,
      onIssueOpen: l,
      onBoardChanged: b,
      onError: u[0] || (u[0] = (d) => c.value = !0)
    }, null, 40, ["^board-id", "^can-write", "^sequence"])) : i.value ? (m(), T("p", ga, "Loading " + ye(e.placement.title) + "…", 1)) : (m(), T("p", ya, ye(e.placement.title) + " is temporarily unavailable.", 1));
  }
}), wa = ["data-variant"], xa = { class: "kanban-visually-hidden" }, Sa = {
  key: 0,
  class: "kanban-skeleton-board",
  "aria-hidden": "true"
}, Ma = { class: "kanban-column-head" }, $a = { class: "kanban-skeleton-cards" }, Ca = {
  key: 1,
  class: "kanban-skeleton-issue",
  "aria-hidden": "true"
}, Ia = {
  key: 2,
  class: "kanban-skeleton-rows",
  "aria-hidden": "true"
}, Mn = /* @__PURE__ */ ze({
  __name: "KanbanSkeleton",
  props: {
    variant: {},
    label: {},
    compact: { type: Boolean },
    rows: { default: 5 }
  },
  setup(e) {
    return (t, a) => (m(), T("div", {
      class: "kanban-skeleton",
      "data-variant": e.variant,
      role: "status"
    }, [
      ee("span", xa, ye(e.label), 1),
      e.variant === "board" ? (m(), T("div", Sa, [
        (m(), T(Ie, null, Ne(5, (n) => ee("div", {
          key: n,
          class: "kanban-skeleton-lane"
        }, [
          ee("div", Ma, [
            K(s(ot), {
              animation: "none",
              width: "34%",
              height: "12px"
            })
          ]),
          ee("div", $a, [
            (m(), T(Ie, null, Ne(4, (o) => K(s(ot), {
              key: o,
              class: "kanban-skeleton-card",
              animation: "none",
              height: e.compact ? "60px" : "80px"
            }, null, 8, ["height"])), 64))
          ])
        ])), 64))
      ])) : e.variant === "issue" ? (m(), T("div", Ca, [
        K(s(ot), {
          animation: "none",
          width: "88%",
          height: "48px"
        }),
        (m(), T(Ie, null, Ne(6, (n) => K(s(ot), {
          key: n,
          animation: "none",
          width: "65%",
          height: "28px"
        })), 64)),
        K(s(ot), {
          animation: "none",
          width: "100%",
          height: "58px"
        })
      ])) : (m(), T("div", Ia, [
        (m(!0), T(Ie, null, Ne(e.rows, (n) => (m(), G(s(ot), {
          key: n,
          animation: "none",
          height: "28px"
        }))), 128))
      ]))
    ], 8, wa));
  }
});
function xt(e) {
  return Array.isArray(e) ? e : [];
}
function Ta(e) {
  const a = (e?.view.where && "and" in e.view.where ? e.view.where.and : [e?.view.where]).find((n) => n && "field" in n && n.field === "type");
  if (a && "value" in a) {
    if (a.op === "in" && Array.isArray(a.value)) return new Set(a.value);
    if (a.op === "eq") return /* @__PURE__ */ new Set([a.value]);
  }
}
function Jt(e, t) {
  const a = Ta(t), n = xt(e.compiled.item_types).filter((u) => a ? a.has(u.id) : !u.plugin), o = new Set(n.map((u) => u.process)), i = xt(e.compiled.processes), c = /* @__PURE__ */ new Set(), l = i.filter((u) => o.has(u.id)).flatMap((u) => u.states).filter((u) => !c.has(u.id) && !!c.add(u.id)), b = xt(e.compiled.fields), p = b.find((u) => u.code === "priority");
  return {
    itemTypes: n,
    statuses: l,
    fields: b,
    definitions: i,
    typeLabels: Object.fromEntries(n.map((u) => [u.id, u.title])),
    statusLabels: Object.fromEntries(l.map((u) => [u.id, u.name || u.id])),
    priorityLabels: Object.fromEntries((p?.options ?? []).map((u) => [u.id, u.label ?? u.id]))
  };
}
function _a(e) {
  return ["key", "number"].includes(e.index) && e.access?.read === void 0;
}
function $n(e) {
  return e?.id === "blocked" ? "danger" : e?.category === "completed" || e?.category === "done" || e?.id === "done" ? "success" : e?.category === "started" ? "info" : "secondary";
}
function Rt(e) {
  if (!e || typeof e != "object" || Array.isArray(e)) return;
  const { kind: t, id: a } = e;
  if ((t === "user" || t === "group") && typeof a == "string") return { kind: t, id: a };
}
const St = /* @__PURE__ */ new Map();
function qa(e) {
  let t = St.get(e);
  return t || (t = gn(e).catch((a) => {
    throw St.delete(e), a;
  }), St.set(e, t)), t;
}
const yt = /* @__PURE__ */ ze({
  __name: "ExtensionElement",
  props: {
    placement: {},
    input: {}
  },
  emits: ["filter"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = z(), i = z(!1), c = X(() => Object.fromEntries(Object.entries(a.input).map(([l, b]) => [
      "^" + l,
      b != null && typeof b == "object" ? JSON.stringify(b) : b
    ])));
    return se(() => a.placement.tag, async (l, b, p) => {
      let u = !0;
      if (p(() => {
        u = !1;
      }), o.value = void 0, i.value = !1, !!l)
        try {
          await qa(l), u && (o.value = l);
        } catch {
          u && (i.value = !0);
        }
    }, { immediate: !0 }), Un(() => (i.value = !0, !1)), (l, b) => o.value && !i.value ? (m(), G(mn(o.value), pn({ key: 0 }, c.value, {
      onWorkFilter: b[0] || (b[0] = (p) => n("filter", p.detail))
    }), null, 16)) : H("", !0);
  }
}), Pa = [{ field: "rank" }], bt = 20, Cn = 10, In = 25;
function Nt(...e) {
  const t = e.flatMap((a) => a ? "and" in a ? a.and : [a] : []);
  return t.length > 1 ? { and: t } : t[0];
}
function Gt(e, t) {
  const { where: a, scopes: n, order: o } = e.view, i = Nt(a, ...t.map((l) => l.where)), c = [...n ?? [], ...t.flatMap((l) => l.scope ? [l.scope] : [])];
  return {
    ...i ? { where: i } : {},
    ...c.length ? { scopes: c } : {},
    order: o ?? Pa
  };
}
function Yt(e, t, a, n) {
  return JSON.stringify([e, t, a.view_id, a.view, n]);
}
function Xt(e, t, a, n = bt) {
  return {
    ...e,
    where: Nt(e.where, { field: "state", op: "eq", value: t.state }, t.lane),
    after: t.after,
    min_seq: a,
    limit: n
  };
}
function At(e, t) {
  const a = /* @__PURE__ */ new Map();
  let n, o = !1, i;
  async function c() {
    const l = await e.boardRead(t, "list_views", { limit: 50, after: n });
    for (const b of Array.isArray(l.views) ? l.views : []) {
      if (!("view" in b)) continue;
      const p = b.view?.type;
      (p === "kanban_board" || p === "kanban_backlog") && !a.has(p) && a.set(p, b);
    }
    n = l.after, o = !n;
  }
  return async (l) => {
    for (; !a.has(l) && !o; )
      i ??= c().finally(() => {
        i = void 0;
      }), await i;
    const b = a.get(l);
    if (b) {
      if (b.view.boards || l === "kanban_board" && b.view.group_by !== "state")
        throw new Error("This saved view no longer selects a single Kanban board.");
      return b;
    }
    throw new Error(l === "kanban_board" ? "This board needs a shared Board view." : "This board needs a shared Backlog view.");
  };
}
function Tn(e) {
  return e === "board" ? "kanban_board" : "kanban_backlog";
}
function Ra(e, t, a) {
  if (!(t === "backlog" && a.view.group_by))
    return e.runView(a.view_id, { limit: t === "board" ? Cn : In });
}
function ht(e) {
  if (e.reindexing) throw new Error("Work is indexing this view. Try again shortly.");
  if (e.incomplete || e.group_limited) throw new Error("Work could only read part of this view. Try narrowing the filters.");
  return e;
}
function Aa(e, t, a, n) {
  return e.boardRead(t, "get", { item: { id: a }, include: n });
}
function Bt(e) {
  return typeof e.values.title == "string" ? e.values.title : e.key;
}
const Ba = /^[a-z][a-z0-9._]*-[a-z0-9._-]*$/, _n = /^[a-zA-Z0-9_.-]+(?::[a-zA-Z0-9_.-]+)*$/, Oa = ["card_badge", "drawer_panel", "board_panel", "filter"], La = ["read", "write", "delete", "admin"], Ea = /* @__PURE__ */ new Set(["eq", "neq", "in", "nin", "lt", "lte", "gt", "gte", "has", "is_null", "starts_with", "contains"]);
function et(e) {
  return !!e && typeof e == "object" && !Array.isArray(e);
}
function Je(e) {
  return typeof e == "string" && e.length <= 255 && !!e.trim() && !e.includes("\0");
}
function Fa(e) {
  return !et(e) || !Je(e.id) || !_n.test(e.id) || !Je(e.title) || !Je(e.plugin) || !Je(e.slot) || !Oa.includes(e.slot) || !Je(e.access) || !La.includes(e.access) || !Number.isSafeInteger(e.order) || !Je(e.target) || (e.slot !== "filter" || e.tag !== void 0) && (!Je(e.tag) || !Ba.test(e.tag)) ? !1 : e.slot === "filter" ? /^(field|scope|operand):[\w.:-]+$/.test(e.target) : e.slot === "board_panel" ? /^board:[a-z][a-z0-9_-]*$/.test(e.target) : /^item(?::[\w.-]+)?$/.test(e.target);
}
function Vt(e, t) {
  if (!t.read || !Array.isArray(e)) return [];
  const a = e.filter(Fa).sort((i, c) => i.order - c.order || (i.id < c.id ? -1 : i.id === c.id ? 0 : 1)), n = /* @__PURE__ */ new Map(), o = /* @__PURE__ */ new Set();
  return a.filter((i) => {
    const c = i.slot === "board_panel" ? i.target : i.id, l = n.get(i.slot) ?? 0;
    return !t[i.access] || o.has(c) || l >= 16 ? !1 : (o.add(c), n.set(i.slot, l + 1), !0);
  });
}
function qn(e, t) {
  const a = e.filter((n) => n.slot === "card_badge" && Pn(n, t));
  return { visible: a.slice(0, 2), overflow: a.slice(2) };
}
function Pn(e, t) {
  return e.target === "item" || e.target === "item:" + t;
}
function za(e, t) {
  return {
    panels: e.filter((a) => a.slot === "drawer_panel" && Pn(a, t)),
    badges: qn(e, t).overflow
  };
}
function Rn(e) {
  return { id: e.id, key: e.key, type: e.type, state: e.state, title: Bt(e) };
}
function mt(e, t = 0) {
  return e === null || typeof e == "boolean" || typeof e == "string" ? !0 : typeof e == "number" ? Number.isFinite(e) : t >= 3 ? !1 : Array.isArray(e) ? e.length <= 100 && e.every((a) => mt(a, t + 1)) : et(e) && Object.entries(e).length <= 16 && Object.entries(e).every(([a, n]) => /^[a-zA-Z][\w]*$/.test(a) && mt(n, t + 1));
}
function Na(e, t) {
  if (e.slot !== "filter" || !et(t)) return;
  const a = e.target.indexOf(":"), n = e.target.slice(0, a), o = e.target.slice(a + 1);
  if (n === "scope")
    return t.id !== o || !et(t.where) || !mt(t.where) || Object.keys(t).length !== 2 || !Object.values(t.where).every(et) ? void 0 : { scope: { id: o, where: t.where } };
  if (!(Object.keys(t).length !== 3 || !Je(t.field) || !_n.test(t.field) || !Je(t.op) || !Ea.has(t.op))) {
    if (n === "field" && t.field === o && mt(t.value))
      return { where: { field: o, op: t.op, value: t.value } };
    if (n === "operand" && et(t.value) && Object.keys(t.value).length === 1) {
      const i = t.value.$operand;
      return !et(i) || i.id !== o || !mt(i) ? void 0 : { where: { field: t.field, op: t.op, value: { $operand: i } } };
    }
  }
}
const An = {
  epic: "tabler:bolt",
  story: "tabler:bookmark",
  task: "tabler:square-check",
  bug: "tabler:bug",
  sub_task: "tabler:subtask"
}, Ot = {
  highest: "tabler:chevrons-up",
  high: "tabler:chevron-up",
  medium: "tabler:equal",
  low: "tabler:chevron-down",
  lowest: "tabler:chevrons-down"
};
function Va(e) {
  return An[e] ?? "tabler:point";
}
const Zt = ["blue", "violet", "amber", "success", "info"];
function Qt(e) {
  let t = 0;
  for (const a of e) t = Math.imul(t, 31) + a.charCodeAt(0) | 0;
  return Zt[Math.abs(t) % Zt.length];
}
function ja(e) {
  return e?.trim().split(/\s+/).slice(0, 2).map((t) => Array.from(t)[0]).join("").toUpperCase();
}
const Wa = [
  .../* @__PURE__ */ new Set([
    ...Object.values(An),
    ...Object.values(Ot),
    "tabler:point",
    "tabler:flag",
    "tabler:user",
    "tabler:grip-vertical"
  ])
];
function Bn(e) {
  return "kanban-glyph-" + e.replace(/[^a-z0-9]+/gi, "-");
}
const at = ({ name: e }) => Wt(
  "svg",
  { class: "kanban-glyph", viewBox: "0 0 24 24", "aria-hidden": "true", focusable: "false" },
  [Wt("use", { href: "#" + Bn(e) })]
);
at.props = ["name"];
const Da = {
  key: 0,
  class: "kanban-person"
}, Ua = ["title", "aria-label"], Ha = /* @__PURE__ */ ze({
  __name: "IssueAssignee",
  props: {
    id: {},
    name: {},
    text: { type: Boolean }
  },
  setup(e) {
    const t = e, a = X(() => t.name || "Assigned"), n = X(() => ja(t.name));
    return (o, i) => e.text ? (m(), T("span", Da, [
      ee("span", {
        class: Xe(["kanban-assignee", "kanban-tone-" + s(Qt)(e.id)]),
        "aria-hidden": "true"
      }, [
        n.value ? (m(), T(Ie, { key: 0 }, [
          nt(ye(n.value), 1)
        ], 64)) : (m(), G(s(at), {
          key: 1,
          name: "tabler:user"
        }))
      ], 2),
      ee("span", null, ye(a.value), 1)
    ])) : (m(), T("span", {
      key: 1,
      class: Xe(["kanban-assignee", "kanban-tone-" + s(Qt)(e.id)]),
      title: a.value,
      role: "img",
      "aria-label": a.value
    }, [
      n.value ? (m(), T(Ie, { key: 0 }, [
        nt(ye(n.value), 1)
      ], 64)) : (m(), G(s(at), {
        key: 1,
        name: "tabler:user"
      }))
    ], 10, Ua));
  }
}), Ka = {
  key: 0,
  class: "kanban-priority-label"
}, Ja = ["data-priority"], Ga = ["data-priority", "aria-label", "title"], Ya = /* @__PURE__ */ ze({
  __name: "IssuePriority",
  props: {
    priority: {},
    label: {},
    text: { type: Boolean }
  },
  setup(e) {
    return (t, a) => e.text ? (m(), T("span", Ka, [
      ee("span", {
        class: "kanban-card-priority",
        "data-priority": e.priority,
        "aria-hidden": "true"
      }, [
        K(s(at), {
          name: s(Ot)[e.priority] ?? "tabler:flag"
        }, null, 8, ["name"])
      ], 8, Ja),
      nt(" " + ye(e.label ?? e.priority), 1)
    ])) : (m(), T("span", {
      key: 1,
      class: "kanban-card-priority",
      role: "img",
      "data-priority": e.priority,
      "aria-label": "Priority: " + (e.label ?? e.priority),
      title: "Priority: " + (e.label ?? e.priority)
    }, [
      K(s(at), {
        name: s(Ot)[e.priority] ?? "tabler:flag"
      }, null, 8, ["name"])
    ], 8, Ga));
  }
}), Xa = ["data-type", "aria-label", "title"], Za = /* @__PURE__ */ ze({
  __name: "IssueType",
  props: {
    type: {},
    label: {}
  },
  setup(e) {
    return (t, a) => (m(), T("span", {
      class: "kanban-card-type",
      role: "img",
      "data-type": e.type,
      "aria-label": e.label ?? e.type,
      title: e.label ?? e.type
    }, [
      K(s(at), {
        name: s(Va)(e.type)
      }, null, 8, ["name"])
    ], 8, Xa));
  }
}), Qa = ["data-key", "data-card-id", "data-compact", "aria-busy"], ei = ["tabindex", "aria-label", "title"], ti = { dir: "auto" }, ni = { class: "kanban-card-meta" }, ai = { class: "kanban-card-key" }, ii = {
  key: 1,
  class: "kanban-card-badges"
}, oi = ["title"], si = ["title"], ri = { key: 0 }, li = ["title", "aria-label"], ui = ["tabindex", "aria-label", "aria-describedby", "disabled"], en = /* @__PURE__ */ ze({
  __name: "IssueCard",
  props: {
    item: {},
    context: {},
    placements: {},
    tabIndex: {},
    writable: { type: Boolean },
    pending: { type: Boolean },
    compact: { type: Boolean },
    person: {},
    parent: {},
    moveHelp: {}
  },
  emits: ["open", "menu", "focus", "prefetch", "cancelPrefetch", "pointer", "pickup"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = X(() => Bt(a.item)), i = X(() => qn(a.placements, a.item.type).visible), c = X(() => typeof a.item.values.priority == "string" ? a.item.values.priority : void 0), l = X(() => Rt(a.item.values.assignee)), b = X(() => {
      const p = a.item.values.labels;
      return Array.isArray(p) ? p.filter((u) => typeof u == "string") : [];
    });
    return (p, u) => (m(), T("article", {
      class: "kanban-card kx-card",
      "data-key": e.item.key,
      "data-card-id": e.item.id,
      "data-compact": e.compact || void 0,
      "aria-busy": e.pending || void 0,
      onPointerenter: u[6] || (u[6] = (d) => n("prefetch")),
      onPointerleave: u[7] || (u[7] = (d) => n("cancelPrefetch"))
    }, [
      ee("button", {
        type: "button",
        class: "kanban-card-title kx-focus-outline",
        tabindex: e.tabIndex,
        "aria-label": e.item.key + " " + o.value,
        title: o.value,
        onFocus: u[0] || (u[0] = (d) => {
          n("focus"), n("prefetch");
        }),
        onBlur: u[1] || (u[1] = (d) => n("cancelPrefetch")),
        onClick: u[2] || (u[2] = (d) => n("open"))
      }, [
        ee("span", ti, ye(o.value), 1)
      ], 40, ei),
      ee("div", ni, [
        K(Za, {
          type: e.item.type,
          label: e.context.typeLabels[e.item.type]
        }, null, 8, ["type", "label"]),
        ee("span", ai, ye(e.item.key), 1),
        c.value ? (m(), G(Ya, {
          key: 0,
          priority: c.value,
          label: e.context.priorityLabels[c.value]
        }, null, 8, ["priority", "label"])) : H("", !0),
        i.value.length || b.value.length || e.parent ? (m(), T("div", ii, [
          e.parent ? (m(), T("span", {
            key: 0,
            class: "kanban-card-chip kx-tag-sm kx-tone-violet",
            "data-parent": "",
            title: "Parent: " + e.parent.key + " " + s(Bt)(e.parent)
          }, [
            ee("span", null, ye(e.parent.key), 1)
          ], 8, oi)) : b.value.length ? (m(), T("span", {
            key: 1,
            class: "kanban-card-chip kx-tag-sm kx-tone-neutral",
            title: "Labels: " + b.value.join(", ")
          }, [
            ee("span", null, ye(b.value[0]), 1),
            b.value.length > 1 ? (m(), T("b", ri, "+" + ye(b.value.length - 1), 1)) : H("", !0)
          ], 8, si)) : H("", !0),
          (m(!0), T(Ie, null, Ne(i.value, (d) => (m(), G(yt, {
            key: d.id,
            placement: d,
            input: { item: s(Rn)(e.item) }
          }, null, 8, ["placement", "input"]))), 128))
        ])) : H("", !0),
        typeof e.item.values.story_points == "number" ? (m(), T("span", {
          key: 2,
          class: "kanban-points",
          title: e.item.values.story_points + " story points",
          "aria-label": e.item.values.story_points + " story points"
        }, ye(e.item.values.story_points), 9, li)) : H("", !0),
        l.value ? (m(), G(Ha, {
          key: 3,
          id: l.value.id,
          name: e.person
        }, null, 8, ["id", "name"])) : H("", !0)
      ]),
      e.writable ? (m(), T("button", {
        key: 0,
        type: "button",
        class: "kx-iconbtn kx-focus-outline kanban-card-menu",
        tabindex: e.tabIndex,
        "aria-label": "Move " + e.item.key,
        "aria-describedby": e.moveHelp,
        "aria-haspopup": "menu",
        disabled: e.pending,
        title: "Drag to move, or click for move options",
        onPointerdown: u[3] || (u[3] = (d) => n("pointer", d)),
        onKeydown: u[4] || (u[4] = (d) => n("pickup", d)),
        onClick: u[5] || (u[5] = (d) => n("menu", d))
      }, [
        K(s(at), { name: "tabler:grip-vertical" })
      ], 40, ui)) : H("", !0)
    ], 40, Qa));
  }
}), On = 8, ci = 18;
function Ln(e, t, a, n, o, i) {
  const c = Math.max(0, Math.floor(e / a) - 1), l = Math.min(n, c + o, Math.ceil((e + t) / a) + 1);
  return Array.from({ length: Math.max(0, l - c) }, (p, u) => u + c);
}
function di(e, t, a, n, o) {
  return Ln(e, t, a, n, On);
}
function fi(e, t, a, n, o) {
  return Ln(e, t, a, n, ci);
}
function vi(e, t, a, n, o, i = "after") {
  if (e === o) return;
  const c = n.filter((d) => d !== e), l = o === void 0 ? -1 : c.indexOf(o);
  if (o !== void 0 && l < 0) return;
  const b = l < 0 ? c.length : l + (i === "after" ? 1 : 0), p = c[b], u = c[b - 1];
  if (!(t === a && (n.indexOf(e) === b || !p && !u)))
    return { item: e, source: t, target: a, ...u ? { after: u } : {}, ...p ? { before: p } : {} };
}
const Ye = (e, t, a) => Math.max(t, Math.min(a, e)), dt = ({ x: e, y: t }) => "translate3d(" + e + "px," + t + "px,0)", Mt = (e) => ({ x: e.clientX, y: e.clientY });
function tn(e, t, a) {
  const n = Math.min(48, (a - t) / 3);
  return e < t + n ? -Math.round(18 * Ye((t + n - e) / n, 0, 1)) : e > a - n ? Math.round(18 * Ye((e - a + n) / n, 0, 1)) : 0;
}
function bi(e) {
  const t = ue(), a = z(), n = ue(), o = ue(), i = z(!1), c = z(""), l = z(!1);
  let b, p = 0, u, d, L, _, Z = !1;
  const B = (r) => e.columns().find((h) => h.id === r), C = (r) => e.columns().findIndex((h) => h.id === r), w = (r) => e.columnElement(C(r))?.querySelector(".kanban-column-body");
  function F(r) {
    L = r, a.value ? a.value.style.transform = dt(r) : o.value && (o.value = { ...o.value, transform: dt(r) });
  }
  function Y(r) {
    L = { x: r.left, y: r.top }, o.value = { width: r.width + "px", height: r.height + "px", transform: dt(L) };
  }
  function V(r) {
    const h = t.value;
    !h || h.target.column === r.column && h.target.row === r.row || (t.value = { ...h, target: r }, h.target.column !== r.column && e.hold([.../* @__PURE__ */ new Set([h.source.column, r.column])]), c.value = B(r.column)?.title + ", position " + (r.row + 1) + ".");
  }
  function Te(r, h, y, N) {
    t.value = { item: r, source: h, target: h, keyboard: N }, n.value = r, Y(y), e.hold([h.column]), c.value = "Picked up " + r.key + ". " + B(h.column)?.title + ", position " + (h.row + 1) + ".", N && e.viewport.value?.focus({ preventScroll: !0 });
  }
  function ce(r, h, y) {
    if (r.button !== 0 || !r.isPrimary || b || t.value || l.value || !e.canMove(y.id)) return;
    const N = r.currentTarget.closest("[data-card-id]");
    if (!N) return;
    const q = Mt(r);
    b = {
      id: r.pointerId,
      source: h,
      item: y,
      rect: N.getBoundingClientRect(),
      start: q,
      point: q,
      overBoard: !0,
      rtl: getComputedStyle(N).direction === "rtl"
    };
  }
  function re(r) {
    const h = b;
    if (!(!h || r.pointerId !== h.id)) {
      if (h.point = Mt(r), !t.value) {
        if (Math.hypot(h.point.x - h.start.x, h.point.y - h.start.y) < 5) return;
        e.viewport.value?.setPointerCapture(h.id), Te(h.item, h.source, h.rect, !1);
      }
      p || (p = requestAnimationFrame(we));
    }
  }
  function Ae(r, h) {
    const y = e.viewport.value;
    if (!y) return;
    const { x: N, y: q } = r.point, U = y.getBoundingClientRect();
    if (r.overBoard = N >= U.left && N <= U.right && q >= U.top && q <= U.bottom, !r.overBoard) return;
    const ae = y.scrollLeft, ie = r.rtl ? U.right - N - ae : N - U.left + ae, pe = Ye(Math.floor(ie / e.columnStride()), 0, e.columns().length - 1), fe = e.columns()[pe], ve = e.columnElement(pe)?.querySelector(".kanban-column-body");
    if (!fe || !ve) return;
    const Ve = ve.getBoundingClientRect(), Me = ve.scrollTop, k = e.rowStride(), S = fe.items.length - +(fe.id === h.source.column);
    let P = q - Ve.top - e.rowGap() + Me;
    const D = h.target.column === fe.id ? h.target.row : void 0;
    D !== void 0 && P >= D * k && (P = Math.max(D * k, P - k)), V({ column: fe.id, row: Ye(Math.floor(P / k + 0.5), 0, S) });
    const be = tn(N, U.left, U.right), $e = tn(q, Ve.top, U.bottom), _e = be ? y.scrollWidth - y.clientWidth : 0, Fe = be ? Ye(ae + be, r.rtl ? -_e : 0, r.rtl ? 0 : _e) : ae, We = $e ? Ye(Me + $e, 0, ve.scrollHeight - ve.clientHeight) : Me;
    return { viewport: y, scroll: ve, oldX: ae, oldY: Me, nextX: Fe, nextY: We };
  }
  function we() {
    p = 0;
    const r = b, h = t.value;
    if (!r || !h) return;
    const y = Ae(r, h);
    if (Pe(r), !y) return;
    const { oldX: N, oldY: q, nextX: U, nextY: ae } = y;
    N !== U && (y.viewport.scrollLeft = U), q !== ae && (y.scroll.scrollTop = ae), (N !== U || q !== ae) && (p = requestAnimationFrame(we));
  }
  function Pe(r) {
    F({
      x: r.rect.left + r.point.x - r.start.x,
      y: r.rect.top + r.point.y - r.start.y
    });
  }
  function Le() {
    b && e.viewport.value?.hasPointerCapture(b.id) && e.viewport.value.releasePointerCapture(b.id), b = void 0, cancelAnimationFrame(p), p = 0;
  }
  function Ee(r) {
    const h = b;
    if (!h || r.pointerId !== h.id) return;
    const y = t.value;
    y && r.type === "pointerup" && (h.point = Mt(r), Ae(h, y), Pe(h)), Le(), y && (r.type === "pointerup" && h.overBoard ? E() : J());
  }
  function de(r) {
    const h = w(r.column);
    if (!h) return;
    const y = h.querySelector(".kanban-row-track")?.getBoundingClientRect();
    if (!y) return;
    const N = y.top + r.row * e.rowStride(), q = h.getBoundingClientRect(), U = e.viewport.value?.getBoundingClientRect();
    if (!(!U || N + e.rowStride() < q.top || N > q.bottom || y.right < U.left || y.left > U.right))
      return { x: y.left, y: N };
  }
  async function xe(r) {
    const h = a.value;
    if (!h || u?.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const y = r ? { transform: dt(r) } : { opacity: 0 };
    d?.cancel(), d = h.animate([{ transform: dt(L) }, y], {
      duration: 150,
      easing: "cubic-bezier(.2,.75,.25,1)",
      fill: "forwards"
    }), await d.finished.catch(() => {
    }), r && F(r), d?.cancel();
  }
  function Ce(r, h, y) {
    const q = y.items.filter((U) => U.id !== r.item.id)[r.target.row];
    return vi(
      r.item.id,
      h.state,
      y.state,
      y.items.map((U) => U.id),
      q?.id,
      q ? "before" : "after"
    );
  }
  function O() {
    o.value = void 0, n.value = void 0, i.value = !1;
  }
  async function J(r = !0) {
    const h = t.value;
    if (!h || l.value) return;
    Le(), l.value = !0, t.value = void 0, e.hold([]), await He(), await xe(de(h.source)), O(), c.value = "Move cancelled.", l.value = !1;
    const y = B(h.source.column);
    r && h.keyboard && y && await e.focus(h.item.id, y.state);
  }
  function me() {
    const r = t.value;
    if (!_ || !r) return;
    const h = B(r.source.column), y = B(r.target.column);
    (!h || !y || (_.sequence === void 0 ? h !== _.source && y !== _.target : (h.asOf ?? -1) >= _.sequence && (y.asOf ?? -1) >= _.sequence)) && (t.value = void 0, _ = void 0, l.value = !1);
  }
  se(e.columns, me);
  async function E() {
    const r = t.value;
    if (!r || l.value) return;
    const h = B(r.source.column), y = B(r.target.column), N = h && y && Ce(r, h, y);
    if (!h || !y || !N || !e.canMove(r.item.id)) {
      await J();
      return;
    }
    l.value = !0;
    const q = de(r.target);
    t.value = { ...r, placed: !0 }, e.hold([]);
    const U = e.move(N);
    await He(), await xe(q), i.value = !0;
    const ae = await U;
    if (!Z) {
      if (ae.status === "applied") {
        O(), c.value = "Moved " + r.item.key + " to " + y.title + ".", _ = { sequence: ae.sequence, source: h, target: y }, me(), r.keyboard && await e.focus(r.item.id, y.state);
        return;
      }
      i.value = !1, t.value = void 0, await He(), await xe(de(r.source)), O(), c.value = ae.status === "fields" ? "Complete the required fields to move " + r.item.key + "." : "Move refused. " + r.item.key + " returned to " + h.title + ".", l.value = !1, r.keyboard && ae.status !== "fields" && await e.focus(r.item.id, h.state);
    }
  }
  function M(r, h, y) {
    if (r.key !== " " || t.value || l.value || !e.canMove(y.id)) return;
    const N = r.currentTarget.closest("[data-card-id]");
    N && (r.preventDefault(), r.stopPropagation(), Te(y, h, N.getBoundingClientRect(), !0));
  }
  async function W(r) {
    const h = t.value;
    if (!h?.keyboard || h.placed || l.value) return;
    const { key: y } = r;
    if (y === "Tab") {
      J(!1);
      return;
    }
    if (![" ", "Enter", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"].includes(y)) return;
    if (r.preventDefault(), y === " " || y === "Enter") {
      await E();
      return;
    }
    const N = y === "ArrowLeft" || y === "ArrowRight", q = y === "ArrowLeft" || y === "ArrowUp" ? -1 : 1, U = e.viewport.value && getComputedStyle(e.viewport.value).direction === "rtl", ae = C(h.target.column), ie = e.columns()[Ye(ae + (N ? q * (U ? -1 : 1) : 0), 0, e.columns().length - 1)];
    if (!ie) return;
    const pe = Ye(h.target.row + (N ? 0 : q), 0, ie.items.length - +(ie.id === h.source.column));
    V({ column: ie.id, row: pe }), await e.reveal(ie.id, pe);
    const fe = de({ column: ie.id, row: pe });
    fe && t.value?.target.column === ie.id && t.value.target.row === pe && F(fe);
  }
  function Q(r) {
    r.key !== "Escape" || !t.value || l.value || (r.preventDefault(), r.stopPropagation(), J());
  }
  function ke() {
    t.value && !l.value ? J(!1) : b && Le();
  }
  return se([e.viewport, e.active], ([r, h], y, N) => {
    const q = r?.ownerDocument.defaultView;
    !h || !q || (u = q, q.addEventListener("pointermove", re, { passive: !0 }), q.addEventListener("pointerup", Ee), q.addEventListener("pointercancel", Ee), q.addEventListener("keydown", Q, !0), q.addEventListener("blur", ke), N(() => {
      q.removeEventListener("pointermove", re), q.removeEventListener("pointerup", Ee), q.removeEventListener("pointercancel", Ee), q.removeEventListener("keydown", Q, !0), q.removeEventListener("blur", ke), Le(), t.value && !l.value && J(!1);
    }));
  }, { flush: "post" }), it(() => {
    Z = !0, Le(), d?.cancel(), e.hold([]);
  }), { pick: t, moving: l, lift: a, liftItem: n, liftBox: o, landing: i, announcement: c, begin: ce, pickup: M, keyboard: W, finish: E, start: Te, setTarget: V };
}
const mi = {
  key: 0,
  class: "kanban-window-tools"
}, pi = {
  key: 1,
  class: "kanban-status-nav",
  "aria-label": "Jump to status"
}, hi = ["data-moving", "data-compact"], gi = { class: "kanban-column-head" }, yi = ["data-status-tone"], ki = ["title"], wi = ["aria-label"], xi = ["onScrollPassive"], Si = ["onKeydown"], Mi = {
  key: 1,
  class: "kanban-drop-slot",
  "aria-hidden": "true"
}, $i = {
  key: 0,
  class: "kanban-column-footer"
}, Ci = {
  key: 0,
  role: "alert"
}, Ii = {
  key: 1,
  class: "kanban-column-empty"
}, Ti = ["id"], _i = {
  class: "kanban-visually-hidden",
  role: "status"
}, nn = 2, qi = /* @__PURE__ */ ze({
  __name: "BoardViewport",
  props: {
    columns: {},
    context: {},
    placements: {},
    writable: { type: Boolean },
    active: { type: Boolean },
    compact: { type: Boolean },
    frozen: { type: Boolean },
    openIssueState: {},
    statusHost: {},
    move: { type: Function },
    pendingIds: {},
    paging: {},
    person: { type: Function },
    destinations: { type: Function }
  },
  emits: ["open", "more", "prefetch", "cancelPrefetch", "visible", "hold", "window"],
  setup(e, { expose: t, emit: a }) {
    const n = e, o = a, i = z(), c = z(), l = ue([]), b = z(0), p = z(0), u = z(0), d = z(), L = ue(/* @__PURE__ */ new Map()), _ = Et(), Z = z(0), B = z(0), C = X(() => (n.compact ? 60 : 80) + B.value), w = X(() => b.value <= 520), F = z(0);
    se(b, (f) => {
      (!n.frozen || !F.value) && (F.value = f);
    }, { immediate: !0 });
    const Y = X(() => Math.max(
      (w.value ? 260 : 216) + Z.value,
      (F.value + Z.value) / Math.min(5, n.columns.length || 1)
    )), V = X(() => Math.max(b.value, Y.value * n.columns.length - Z.value)), Te = X(() => {
      const f = n.openIssueState;
      if (!f) return -1;
      const g = typeof f == "string" ? [f] : Object.values(f);
      return n.columns.findIndex((v) => g.includes(v.state));
    });
    se([Te, b, Y], ([f]) => {
      f >= 0 && b.value && $e(f);
    }, { flush: "post" });
    const ce = bi({
      viewport: i,
      active: () => n.active,
      columns: () => n.columns,
      columnElement: be,
      columnStride: () => Y.value,
      rowStride: () => C.value,
      rowGap: () => B.value,
      canMove: fe,
      hold: (f) => o("hold", f),
      move: (f) => n.move(f),
      reveal: _e,
      focus: (f, g) => Fe(f, g, !0)
    }), { pick: re, moving: Ae, lift: we, liftItem: Pe, liftBox: Le, landing: Ee, announcement: de } = ce, xe = X((f) => {
      if (!b.value || !p.value) return [];
      const g = di(u.value, b.value, Y.value, n.columns.length), v = re.value ? [re.value.source.column, re.value.target.column].map((I) => n.columns.findIndex((R) => R.id === I)) : [];
      for (const I of new Set(v))
        if (!(I < 0 || g.includes(I))) {
          if (g.length === On) {
            const R = g.find((A) => A * Y.value < u.value - Y.value && !v.includes(A)) ?? [...g].reverse().find((A) => !v.includes(A));
            R !== void 0 && g.splice(g.indexOf(R), 1);
          }
          g.push(I);
        }
      return v.length && g.sort((I, R) => I - R), f?.length === g.length && g.every((I, R) => I === f[R]) ? f : g;
    }), Ce = ue([]);
    let O = 0;
    function J() {
      O = 0;
      const f = xe.value, g = Ce.value.filter((A) => f.includes(A)), v = f.filter((A) => !g.includes(A)), I = (A) => A * Y.value < u.value + b.value && (A + 1) * Y.value > u.value, R = [...v.filter(I), ...v.filter((A) => !I(A))].slice(0, nn);
      Ce.value = [...g, ...R].sort((A, le) => A - le), v.length > R.length && (O = requestAnimationFrame(J));
    }
    se(xe, (f) => {
      cancelAnimationFrame(O), O = 0, f.filter((v) => !Ce.value.includes(v)).length <= nn || !Ce.value.length || re.value ? Ce.value = f : J();
    }, { immediate: !0 });
    const me = X(() => u.value === 0 ? n.columns[0]?.id : u.value >= V.value - b.value - 1 ? n.columns.at(-1)?.id : n.columns[Math.round(u.value / Y.value)]?.id), E = X(() => n.columns.map((f) => ({ id: f.id, title: f.title + " (" + f.count + ")" }))), M = X(() => new Map(n.columns.flatMap((f) => f.items.map((g) => [g.id, g]))));
    function W(f) {
      return f.parent ? M.value.get(f.parent) : void 0;
    }
    const Q = X(() => Object.fromEntries(n.context.statuses.map((f) => [f.id, $n(f)]))), ke = X(() => Ce.value.find((f) => n.columns[f].items.length > 0));
    let r, h = 0, y = 0, N;
    const q = /* @__PURE__ */ new Map();
    se(() => Ce.value.map((f) => n.columns[f].id).join("\0"), () => {
      o("visible", Ce.value.map((f) => n.columns[f].id));
    }, { immediate: !0 }), se(() => n.columns, async (f, g) => {
      const v = new Map(L.value), I = C.value;
      for (const R of Ce.value) {
        const A = f[R], le = g.find((Re) => Re.id === A.id), oe = be(R)?.querySelector(".kanban-column-body");
        if (!le || !oe || le === A || !oe.scrollTop || re.value?.source.column === A.id || re.value?.target.column === A.id) continue;
        const he = Math.floor(oe.scrollTop / I), Se = le.items[he], ge = Se && A.items.findIndex((Re) => Re.id === Se.id);
        ge !== void 0 && ge >= 0 && he !== ge && v.set(A.id, oe.scrollTop + (ge - he) * I);
      }
      [...v].every(([R, A]) => L.value.get(R) === A) || await U(v);
    }), se(C, (f, g) => {
      const v = new Map([...L.value, ...q]);
      q.clear();
      for (const [I, R] of v) v.set(I, R * f / g);
      U(v);
    }), Hn(() => {
      const f = i.value;
      if (!f) return;
      const g = () => {
        const v = getComputedStyle(f);
        B.value = parseFloat(v.rowGap) || 0, Z.value = parseFloat(v.columnGap) || 0, b.value = f.clientWidth, p.value = f.clientHeight;
      };
      g(), r = new ResizeObserver(([v]) => {
        !v || v.contentRect.width <= 0 || g();
      }), r.observe(f);
    }), se(() => n.active, (f) => {
      f || (cancelAnimationFrame(y), y = 0, q.clear(), N = void 0, h++, c.value?.hide());
    }), it(() => {
      r?.disconnect(), cancelAnimationFrame(y), cancelAnimationFrame(O), h++;
    });
    async function U(f) {
      L.value = f, await He();
      for (const g of Ce.value) {
        const v = be(g)?.querySelector(".kanban-column-body");
        v && (v.scrollTop = f.get(n.columns[g].id) ?? 0);
      }
    }
    const ae = X((f) => {
      const g = Ce.value.map(v);
      return f?.length === g.length && g.every((I, R) => I === f[R]) ? f : g;
      function v(I) {
        const R = n.columns[I], A = re.value, le = A?.source.column === R.id, oe = A?.target.column === R.id;
        let he = -1;
        if (A && (le || oe && A.placed)) {
          const je = A.source.row;
          he = R.items[je]?.id === A.item.id ? je : R.items.findIndex((pt) => pt.id === A.item.id);
        }
        const Se = R.items.length - +(he >= 0), ge = A && oe ? Math.min(A.target.row, Se) : -1, Re = Se + +(ge >= 0), $ = fi(L.value.get(R.id) ?? 0, Math.max(0, p.value - 40), C.value, Re), x = le || oe ? A : void 0, j = A?.placed ? Number(oe && he < 0) - Number(le && !oe && he >= 0) : 0, ne = R.count + j, te = f?.find((je) => je.index === I);
        if (te?.column.items === R.items && te.preview === x && $.length === te.window.length && $[0] === te.window[0] && te.slots === Re)
          return te.column === R ? te : { ...te, column: R, count: ne };
        const De = $.map((je) => {
          if (je === ge) return { row: je, base: je, item: A?.placed ? A.item : void 0 };
          const pt = je - +(ge >= 0 && je > ge), jt = pt + +(he >= 0 && pt >= he);
          return { row: je, base: jt, item: R.items[jt] };
        });
        return { column: R, index: I, rows: De, window: $, slots: Re, count: ne, target: oe && !A?.placed, preview: x };
      }
    });
    function ie(f, g) {
      return d.value ? g.some(({ item: v }) => v?.id === d.value) ? d.value : "" : f === ke.value ? "first" : "";
    }
    function pe(f, g, v) {
      return d.value === f.id || !d.value && g === ke.value && v === 0 ? 0 : -1;
    }
    function fe(f) {
      return n.writable && !n.pendingIds.has(f);
    }
    function ve() {
      return i.value && getComputedStyle(i.value).direction === "rtl";
    }
    function Ve(f, g) {
      q.set(f, g.currentTarget.scrollTop), k();
    }
    function Me(f) {
      N = Math.abs(f.currentTarget.scrollLeft), k();
    }
    function k() {
      y || (y = requestAnimationFrame(() => {
        if (y = 0, N !== void 0 && (u.value = N, N = void 0), q.size) {
          L.value = new Map([...L.value, ...q]);
          for (const [f, g] of q) o("window", f, Math.floor(g / C.value));
          q.clear();
        }
      }));
    }
    const S = {
      mounted(f, { value: g }) {
        const v = L.value.get(g);
        v && (f.scrollTop = v);
      }
    };
    async function P(f) {
      const g = i.value;
      f < 0 || !g || (u.value = Math.min(f * Y.value, g.scrollWidth - g.clientWidth), await He(), g.scrollLeft = ve() ? -u.value : u.value);
    }
    function D(f) {
      return P(n.columns.findIndex((g) => g.id === f));
    }
    function be(f) {
      return i.value?.querySelector('[data-column-index="' + f + '"]');
    }
    function $e(f) {
      const g = f * Y.value, v = Math.abs(i.value?.scrollLeft ?? 0);
      if (g < v || g + Y.value - Z.value > v + b.value) return P(f);
    }
    async function _e(f, g) {
      const v = n.columns.findIndex((A) => A.id === f);
      await $e(v), await He();
      const I = be(v)?.querySelector(".kanban-column-body");
      if (!I || g < 0) return;
      const R = g * C.value;
      R < I.scrollTop ? I.scrollTop = R : R + C.value > I.scrollTop + I.clientHeight && (I.scrollTop = R + C.value - I.clientHeight), L.value = new Map(L.value).set(f, I.scrollTop), await He();
    }
    async function Fe(f, g, v = !1) {
      const I = re.value, R = I?.placed && I.item.id === f ? n.columns.find((Se) => Se.id === I.target.column) : n.columns.find((Se) => Se.items.some((ge) => ge.id === f)) ?? n.columns.find((Se) => Se.state === g);
      if (!R) {
        i.value?.focus();
        return;
      }
      const A = I?.placed && I.item.id === f ? I.target.row : R.items.findIndex((Se) => Se.id === f);
      await _e(R.id, A);
      const le = be(n.columns.indexOf(R)), oe = '[data-card-id="' + CSS.escape(f) + '"] ' + (v ? ".kanban-card-menu" : ".kanban-card-title"), he = le?.querySelector(oe);
      if (!he) {
        le?.focus({ preventScroll: !0 });
        return;
      }
      d.value = f, he.focus({ preventScroll: !0 });
    }
    t({ restore: Fe });
    function We(f, g, v) {
      if (!(f.target instanceof HTMLElement) || !f.target.classList.contains("kanban-card-title")) return;
      let I = g, R = v;
      if (f.key === "ArrowDown") R++;
      else if (f.key === "ArrowUp") R--;
      else if (f.key === "ArrowRight") I += ve() ? -1 : 1;
      else if (f.key === "ArrowLeft") I += ve() ? 1 : -1;
      else return;
      const A = n.columns[I], le = A?.items[Math.min(R, A.items.length - 1)];
      !A || !le || (f.preventDefault(), Fe(le.id, A.state));
    }
    async function Ke(f, g, v, I, R) {
      if (re.value || Ae.value || !fe(v)) return;
      const A = n.columns.findIndex(($) => $.id === g), le = n.columns[A], oe = n.columns.find(($) => $.id === I);
      if (!le || !oe) return;
      const he = le.items.findIndex(($) => $.id === v), Se = le.items[he], ge = be(A)?.querySelector('[data-card-id="' + CSS.escape(v) + '"]');
      if (!ge || !Se) return;
      const Re = R ? Math.max(0, Math.min(he + R, le.items.length - 1)) : oe.items.length;
      ce.start(Se, { column: le.id, row: he }, ge.getBoundingClientRect(), f.detail === 0), ce.setTarget({ column: oe.id, row: Re }), await _e(oe.id, Re), await ce.finish();
    }
    async function Ge(f, g, v, I) {
      const R = ++h, A = g.items.length, le = [
        { label: "Move up", disabled: I === 0, command: () => Ke(f, g.id, v.id, g.id, -1) },
        { label: "Move down", disabled: I === A - 1, command: () => Ke(f, g.id, v.id, g.id, 1) }
      ];
      l.value = [...le, { label: "Checking eligible statuses…", disabled: !0 }], c.value?.toggle(f);
      try {
        const oe = await n.destinations(v);
        if (R !== h) return;
        l.value = [...le, ...oe.map((he) => ({
          label: n.context.statusLabels[he] ?? he,
          command: () => {
            const Se = n.columns.find((ge) => ge.state === he);
            Se && Ke(f, g.id, v.id, Se.id);
          }
        }))];
      } catch (oe) {
        R === h && (l.value = [...le, { label: lt(oe).message, disabled: !0 }]);
      }
    }
    function Ze(f) {
      const g = n.paging.get(f.id);
      return g === void 0 || g === !0 ? void 0 : lt(g).message;
    }
    return (f, g) => (m(), T(Ie, null, [
      (m(), G(Ft, {
        to: e.statusHost,
        disabled: !e.statusHost,
        defer: !0
      }, [
        e.active && e.columns.length > 5 ? (m(), T("div", mi, [
          K(s(wt), {
            "model-value": me.value,
            options: E.value,
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Jump to status",
            size: "small",
            "onUpdate:modelValue": D
          }, null, 8, ["model-value", "options"])
        ])) : e.active && w.value && e.columns.length > 1 ? (m(), T("nav", pi, [
          (m(!0), T(Ie, null, Ne(e.columns, (v) => (m(), G(s(Be), {
            key: v.id,
            label: v.title,
            "aria-current": me.value === v.id ? "true" : void 0,
            size: "small",
            outlined: "",
            severity: "secondary",
            onClick: (I) => D(v.id)
          }, null, 8, ["label", "aria-current", "onClick"]))), 128))
        ])) : H("", !0)
      ], 8, ["to", "disabled"])),
      ee("section", {
        ref_key: "viewport",
        ref: i,
        class: "kanban-board-viewport kx-focus-outline",
        "data-moving": !!s(re) || s(Ae) || void 0,
        "data-compact": e.compact || void 0,
        "aria-label": "Workflow board",
        tabindex: "0",
        onScrollPassive: Me,
        onKeydown: g[3] || (g[3] = //@ts-ignore
        (...v) => s(ce).keyboard && s(ce).keyboard(...v))
      }, [
        ee("div", {
          class: "kanban-board-track",
          style: ut({ width: V.value + "px" })
        }, [
          (m(!0), T(Ie, null, Ne(ae.value, ({ column: v, index: I, rows: R, slots: A, count: le, target: oe }, he, Se, ge) => {
            const Re = [
              v,
              I,
              R,
              A,
              le,
              oe,
              Y.value,
              C.value,
              e.context,
              e.placements,
              e.compact,
              e.writable,
              e.pendingIds,
              e.paging,
              ie(I, R),
              ...R.map(({ item: x }) => x && e.person(x)),
              ...R.map(({ item: x }) => x && W(x))
            ];
            if (ge && ge.el && ge.key === v.id && Kn(ge, Re)) return ge;
            const $ = (m(), T("section", {
              key: v.id,
              class: "kanban-column kx-focus-outline",
              style: ut({ width: Y.value - Z.value + "px", insetInlineStart: I * Y.value + "px" }),
              "data-state": v.state,
              "data-column-index": I,
              "data-drop-target": oe || void 0,
              "aria-label": v.title,
              tabindex: "-1"
            }, [
              ee("header", gi, [
                ee("span", {
                  class: "kanban-column-signal",
                  "data-status-tone": Q.value[v.state] ?? "secondary",
                  "aria-hidden": "true"
                }, null, 8, yi),
                ee("h2", {
                  title: v.title
                }, ye(v.title), 9, ki),
                ee("span", {
                  class: "kanban-column-count",
                  "aria-label": le + " issues"
                }, ye(le), 9, wi)
              ]),
              vt((m(), T("div", {
                class: "kanban-column-body",
                onScrollPassive: (x) => Ve(v.id, x)
              }, [
                ee("div", {
                  class: "kanban-row-track",
                  style: ut({ height: A * C.value + "px" })
                }, [
                  (m(!0), T(Ie, null, Ne(R, ({ row: x, base: j, item: ne }) => (m(), T("div", {
                    key: ne?.id ?? "drop-slot",
                    class: "kanban-row",
                    style: ut({
                      insetBlockStart: j * C.value + "px",
                      height: C.value - B.value + "px",
                      transform: x === j ? void 0 : "translateY(" + (x - j) * C.value + "px)"
                    }),
                    onKeydown: (te) => ne && We(te, I, x)
                  }, [
                    ne ? (m(), G(en, {
                      key: 0,
                      item: ne,
                      context: e.context,
                      placements: e.placements,
                      compact: e.compact,
                      writable: e.writable,
                      pending: e.pendingIds.has(ne.id),
                      person: e.person(ne),
                      parent: W(ne),
                      "move-help": s(_),
                      "tab-index": pe(ne, I, x),
                      onOpen: (te) => o("open", ne),
                      onFocus: (te) => d.value = ne.id,
                      onPrefetch: (te) => o("prefetch", ne.id),
                      onCancelPrefetch: g[0] || (g[0] = (te) => o("cancelPrefetch")),
                      onMenu: (te) => Ge(te, v, ne, x),
                      onPickup: (te) => s(ce).pickup(te, { column: v.id, row: x }, ne),
                      onPointer: (te) => s(ce).begin(te, { column: v.id, row: x }, ne)
                    }, null, 8, ["item", "context", "placements", "compact", "writable", "pending", "person", "parent", "move-help", "tab-index", "onOpen", "onFocus", "onPrefetch", "onMenu", "onPickup", "onPointer"])) : (m(), T("div", Mi))
                  ], 44, Si))), 128))
                ], 4),
                v.after ? (m(), T("div", $i, [
                  Ze(v) ? (m(), T("p", Ci, ye(Ze(v)), 1)) : H("", !0),
                  K(s(Be), {
                    label: Ze(v) ? "Retry" : "Load more issues",
                    text: "",
                    size: "small",
                    severity: "secondary",
                    loading: e.paging.get(v.id) === !0,
                    onClick: (x) => o("more", v)
                  }, null, 8, ["label", "loading", "onClick"])
                ])) : A ? H("", !0) : (m(), T("p", Ii, [
                  K(s(Oe), {
                    icon: "tabler:inbox",
                    "aria-hidden": "true"
                  }),
                  g[4] || (g[4] = nt(" No issues", -1))
                ]))
              ], 40, xi)), [
                [S, v.id]
              ])
            ], 12, ["data-state", "data-column-index", "data-drop-target", "aria-label"]));
            return $.memo = Re, $;
          }, g, 1), 128))
        ], 4)
      ], 40, hi),
      s(Le) && s(Pe) ? vt((m(), T("div", {
        key: 0,
        ref_key: "lift",
        ref: we,
        class: "kanban-drag-lift",
        style: ut(s(Le)),
        inert: "",
        "aria-hidden": "true"
      }, [
        K(en, {
          item: s(Pe),
          context: e.context,
          placements: [],
          compact: e.compact,
          writable: e.writable,
          pending: !1,
          person: e.person(s(Pe)),
          parent: W(s(Pe)),
          "tab-index": -1
        }, null, 8, ["item", "context", "compact", "writable", "person", "parent"])
      ], 4)), [
        [gt, !s(Ee)]
      ]) : H("", !0),
      ee("span", {
        id: s(_),
        class: "kanban-visually-hidden"
      }, "Press Space to pick up, use arrow keys to move, and press Space to drop or Escape to cancel.", 8, Ti),
      ee("span", _i, ye(s(de)), 1),
      K(s(Yn), {
        ref_key: "menu",
        ref: c,
        model: l.value,
        popup: ""
      }, null, 8, ["model"])
    ], 64));
  }
});
function an(e, t, a = []) {
  const { item: n, access: o, transitions: i, field_edit: c } = e;
  if (!o.write || n.id !== t.item || n.state !== t.source) return;
  const l = t.before || t.after ? [{
    op: "rank",
    item: n.id,
    ...t.before ? { before: t.before } : {},
    ...t.after ? { after: t.after } : {}
  }] : [];
  if (t.source === t.target)
    return l.length ? (l[0].expect_version = n.version, { operations: l, required: [] }) : void 0;
  const b = i?.find((u) => !u.region && u.to === t.target);
  if (!b) return;
  const p = [.../* @__PURE__ */ new Set([...b.require ?? [], ...a])].filter((u) => n.values[u] == null);
  if (!p.some((u) => c?.[u] !== "editable"))
    return {
      operations: [{ op: "transition", item: n.id, transition: b.id, expect_version: n.version }, ...l],
      required: p
    };
}
const Pi = { class: "kanban-filter-fields" }, Ri = ["for"], Ai = {
  key: 0,
  class: "kanban-filter-chips",
  role: "group",
  "aria-label": "Active filters"
}, Bi = /* @__PURE__ */ ze({
  __name: "FilterBar",
  props: {
    board: {},
    context: {},
    placements: {},
    selection: {},
    control: {}
  },
  emits: ["apply"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = z(), i = z(), c = z(!1), l = Et(), b = X(() => {
      const B = a.context.fields.filter(_a), C = [
        { id: "type", title: "Type", options: a.context.itemTypes.map((w) => ({ id: w.id, label: w.title })) },
        { id: "state", title: "Status", options: a.context.statuses.map((w) => ({ id: w.id, label: w.name })) },
        ...B.filter((w) => w.code === "priority" && w.options?.length).map((w) => ({ id: w.code, title: w.title ?? w.code, options: w.options ?? [] }))
      ];
      for (const w of a.placements) {
        if (w.slot !== "filter" || w.tag || !w.target.startsWith("field:")) continue;
        const F = w.target.slice(6);
        if (C.some((V) => V.id === F)) continue;
        const Y = a.context.fields.find((V) => V.code === F)?.options;
        Y?.length && C.push({ id: F, title: w.title, options: Y });
      }
      return C;
    }), p = X(() => a.placements.filter((B) => B.slot === "filter" && B.tag));
    function u(B, C) {
      const w = a.selection.filter((F) => F.id !== B);
      C && w.push(C), n("apply", w);
    }
    function d(B) {
      const C = a.selection.find((w) => w.id === B)?.selection.where;
      return C && "value" in C ? C.value : void 0;
    }
    function L(B, C) {
      const w = B.options.find((F) => F.id === C);
      u(B.id, w ? {
        id: B.id,
        label: B.title + ": " + (w.label ?? w.id),
        selection: { where: { field: B.id, op: "eq", value: w.id } }
      } : void 0);
    }
    function _(B, C) {
      if (C === null) return u(B.id);
      const w = Na(B, C);
      w && u(B.id, { id: B.id, label: B.title, selection: w });
    }
    function Z() {
      c.value = !0, i.value?.querySelector('[role="combobox"]')?.focus({ preventScroll: !0 });
    }
    return (B, C) => (m(), T(Ie, null, [
      (m(), G(Ft, {
        to: e.control,
        disabled: !e.control
      }, [
        ee("div", {
          ref_key: "anchor",
          ref: i,
          class: "kanban-filter-anchor"
        }, [
          K(s(Be), {
            class: "kanban-filter-trigger",
            label: "Filter",
            badge: e.selection.length ? String(e.selection.length) : void 0,
            "aria-label": "Filter" + (e.selection.length ? ", " + e.selection.length + " active" : ""),
            "aria-haspopup": "dialog",
            "aria-expanded": c.value,
            title: "Filter issues",
            type: "button",
            severity: "secondary",
            outlined: "",
            onClick: C[0] || (C[0] = ft((w) => o.value?.toggle(w), ["stop"]))
          }, {
            icon: qe(({ class: w }) => [
              K(s(Oe), {
                icon: "tabler:filter",
                class: Xe(w),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["badge", "aria-label", "aria-expanded"]),
          K(s(Xn), {
            ref_key: "popover",
            ref: o,
            "append-to": "self",
            pt: { root: { class: "kanban-filter-popover" } },
            "aria-label": "Issue filters",
            onShow: Z,
            onHide: C[1] || (C[1] = (w) => c.value = !1)
          }, {
            default: qe(() => [
              ee("div", Pi, [
                (m(!0), T(Ie, null, Ne(b.value, (w) => (m(), T("div", {
                  key: w.id,
                  class: "kanban-filter-field"
                }, [
                  ee("label", {
                    for: s(l) + "-" + w.id
                  }, ye(w.title), 9, Ri),
                  K(s(wt), {
                    "input-id": s(l) + "-" + w.id,
                    "model-value": d(w.id),
                    options: w.options,
                    "option-label": "label",
                    "option-value": "id",
                    "aria-label": w.title,
                    placeholder: "Any",
                    size: "small",
                    fluid: "",
                    "show-clear": "",
                    "append-to": "self",
                    "onUpdate:modelValue": (F) => L(w, F)
                  }, null, 8, ["input-id", "model-value", "options", "aria-label", "onUpdate:modelValue"])
                ]))), 128)),
                (m(!0), T(Ie, null, Ne(p.value, (w) => (m(), G(yt, {
                  key: w.id,
                  placement: w,
                  input: { board: e.board, target: w.target, selection: e.selection.find((F) => F.id === w.id)?.selection },
                  onFilter: (F) => _(w, F)
                }, null, 8, ["placement", "input", "onFilter"]))), 128))
              ])
            ]),
            _: 1
          }, 512)
        ], 512)
      ], 8, ["to", "disabled"])),
      e.selection.length ? (m(), T("div", Ai, [
        (m(!0), T(Ie, null, Ne(e.selection, (w) => (m(), G(s(Be), {
          key: w.id,
          label: w.label,
          "icon-pos": "right",
          "aria-label": "Remove " + w.label,
          size: "small",
          severity: "secondary",
          outlined: "",
          rounded: "",
          onClick: (F) => u(w.id)
        }, {
          icon: qe(() => [
            K(s(Oe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["label", "aria-label", "onClick"]))), 128)),
        e.selection.length ? (m(), G(s(Be), {
          key: 0,
          label: "Clear filters",
          size: "small",
          text: "",
          severity: "secondary",
          onClick: C[2] || (C[2] = (w) => n("apply", []))
        })) : H("", !0)
      ])) : H("", !0)
    ], 64));
  }
});
function on(e) {
  return { key: crypto.randomUUID(), mode: "atomic", ops: e };
}
async function Oi(e, t, a) {
  const n = await e.boardRead(t, "apply", a), o = (n.outcomes ?? []).find((i) => i.status !== "applied" && i.status !== "unchanged");
  if (o) {
    const i = o.findings?.[0]?.code ?? o.error?.code ?? o.status, c = new Ue({ code: i, retryable: !1 }, o.status === "denied" ? 403 : 409), l = i === "version_mismatch" ? "This issue changed. Open it again to review the latest version before saving." : o.findings?.[0]?.message;
    throw l && (c.message = l), c;
  }
  if (!n.outcomes?.length) throw new Ue({ retryable: !0 });
  return n;
}
const Lt = 200, sn = Lt - bt;
function Li(e, t, a) {
  if (e)
    for (let n = e.length - 1; n >= 0; n--) {
      const o = e[n];
      if (o.row <= t && o.row < a) return o;
    }
}
function rn(e, t, a) {
  const n = /* @__PURE__ */ new Set();
  return [...e, ...t].filter((o) => !n.has(o.id) && !!n.add(o.id)).slice(0, a);
}
function Ei(e, t) {
  let a = e.items.length === t.items.length;
  const n = e.items.map((o, i) => {
    const c = t.items[i];
    return c?.id === o.id && c.version === o.version ? c : (a = !1, o);
  });
  return a ? t.items : n;
}
function Fi(e, t) {
  return t == null ? { field: e, op: "is_null", value: !0 } : { field: e, op: "eq", value: t };
}
function $t(e, t, a, n) {
  const o = new Map(t.filter((c) => typeof c.value == "string").map((c) => [c.value, c]));
  return [.../* @__PURE__ */ new Set([...e.statuses.map((c) => c.id), ...o.keys()])].map((c) => {
    const l = o.get(c);
    return {
      id: n ? JSON.stringify([n, c]) : c,
      state: c,
      title: e.statusLabels[c] ?? c,
      count: l?.count ?? 0,
      items: l?.items ?? [],
      after: l?.after,
      lane: n,
      asOf: a
    };
  });
}
function zi(e, t, a) {
  if (!a) return [{ id: "", columns: $t(e, t.groups ?? [], t.as_of) }];
  const n = /* @__PURE__ */ new Map();
  for (const i of t.groups ?? [])
    for (const c of i.groups ?? []) {
      const l = JSON.stringify(c.value ?? null), b = n.get(l) ?? { value: c.value, buckets: [] };
      b.buckets.push({ ...c, value: i.value, field: "state" }), n.set(l, b);
    }
  const o = e.fields.find((i) => i.code === a);
  return n.size ? Array.from(n, ([i, c]) => {
    const l = c.value, b = l == null ? "No " + (o?.title ?? a) : o?.options?.find((p) => p.id === l)?.label ?? String(l);
    return { id: i, title: b, columns: $t(e, c.buckets, t.as_of, Fi(a, l)) };
  }) : [{ id: "", columns: $t(e, [], t.as_of) }];
}
function Ni(e) {
  const t = /* @__PURE__ */ new Map(), a = ue([]), n = ue(), o = ue([]), i = ue(), c = ue([void 0]), l = z(0), b = ue(), p = z(!1), u = z(!1), d = ue(/* @__PURE__ */ new Map()), L = X(() => Jt(e.schema(), n.value)), _ = zt(), Z = ue([]), B = ue(/* @__PURE__ */ new Set());
  let C = /* @__PURE__ */ new Map(), w = /* @__PURE__ */ new Map(), F = 0, Y = 0, V = 0;
  const Te = () => ({
    filters: a.value,
    saved: n.value,
    lanes: o.value,
    backlog: i.value,
    anchors: c.value,
    backlogIndex: l.value,
    visible: Z.value,
    subgroupLimited: u.value,
    columnEdges: C,
    rowOffsets: w,
    sequence: Y
  }), ce = /* @__PURE__ */ new Map();
  let re = e.firstView;
  function Ae(M, W = !1) {
    rt(M) && (ce.clear(), t.clear(), we(), W || e.accessLost()), b.value = M;
  }
  function we() {
    F++, _(), Y = 0, n.value = void 0, Z.value = [], B.value = /* @__PURE__ */ new Set(), C = /* @__PURE__ */ new Map(), w = /* @__PURE__ */ new Map(), o.value = [], i.value = void 0, c.value = [void 0], l.value = 0, b.value = void 0, u.value = !1, p.value = !1, d.value = /* @__PURE__ */ new Map();
  }
  const Pe = () => JSON.stringify([e.board().board_id, e.schema().generation, e.tab()]);
  se([() => e.board().board_id, () => e.schema().generation, e.tab], ([M, W, Q], [ke, r, h]) => {
    M !== ke && (V = 0), M !== ke || W !== r ? (ce.clear(), t.clear()) : ce.set(h, Te()), a.value = [], we();
    const y = ce.get(Q);
    y && (a.value = y.filters, n.value = y.saved, o.value = y.lanes, i.value = y.backlog, c.value = y.anchors, l.value = y.backlogIndex, Z.value = y.visible, u.value = y.subgroupLimited, C = y.columnEdges, w = y.rowOffsets, Y = y.sequence);
  }, { flush: "sync" }), se(() => e.board().access.read, (M) => {
    M || (ce.clear(), we());
  }, { flush: "sync" }), it(() => {
    F++, _();
  });
  function Le(M) {
    a.value = M, we();
  }
  function Ee(M) {
    return Math.max(Y, V, M ?? 0) || void 0;
  }
  function de(M) {
    const W = e.tab();
    if (W !== "board" && W !== "backlog" || p.value) return;
    const Q = Math.max(V, M ?? 0), ke = W === "backlog" ? !!i.value && i.value.as_of >= Q : !!o.value.length && o.value.every((r) => r.columns.every((h) => !Z.value.length || Z.value.includes(h.id) ? (h.asOf ?? 0) >= Q : !0));
    !b.value && ke || xe({ minSeq: M, revalidate: !1 });
  }
  async function xe({ minSeq: M, revalidate: W } = { revalidate: !1 }, Q) {
    V = Math.max(V, M ?? 0), W && (ce.clear(), t.clear());
    const ke = e.tab();
    if (ke !== "board" && ke !== "backlog") return;
    const r = e.board();
    if (!r.access.read) {
      we();
      return;
    }
    const h = Pe(), y = _(), N = n.value, q = a.value, U = !W && re?.board === r.board_id && re.tab === ke ? re : void 0;
    re = void 0, p.value = !0, b.value = void 0;
    try {
      const ae = e.readView?.() ?? At(e.work, r.board_id), ie = !W && t.get(h) || await (U?.view ?? ae(Tn(ke)));
      if (!y()) return;
      N && Yt(r.board_id, e.schema().generation, N, q) !== Yt(r.board_id, e.schema().generation, ie, q) && (o.value = [], i.value = void 0, c.value = [void 0], l.value = 0, C.clear(), w.clear()), t.set(h, ie);
      const pe = Gt(ie, q), fe = Ee(M), ve = U && !q.length ? await U.page : void 0;
      if (!y()) return;
      const Ve = ve && ve.as_of >= (fe ?? 0) ? ve : void 0;
      if (ke === "backlog") {
        const Me = Q ?? l.value, k = c.value[Me], S = In, P = ht(Ve ?? (q.length || ie.view.group_by ? await e.work.boardRead(r.board_id, "query", { ...pe, limit: S, after: k, min_seq: fe }) : await e.work.runView(ie.view_id, { limit: S, after: k, min_seq: fe })));
        if (!y()) return;
        i.value = P, l.value = Me, Y = Math.max(Y, P.as_of);
      } else {
        const Me = o.value.flatMap((g) => g.columns), k = Me.filter((g) => Z.value.includes(g.id) && !B.value.has(g.id)), S = ie.view.sub_group_by, P = !!Me.length && !W && !S;
        if (P && !k.length) return;
        const D = P ? Nt(pe.where, { field: "state", op: "in", value: k.map((g) => g.state) }) : pe.where, be = Math.min(Lt, Math.max(Cn, ...k.map((g) => g.items.length))), $e = { ...pe, where: D, group_by: "state", sub_group_by: S, limit: be, min_seq: fe };
        let _e = Ve ?? (P || q.length ? await e.work.boardRead(r.board_id, "query", $e) : await e.work.runView(ie.view_id, { limit: be, min_seq: fe }));
        if (!y()) return;
        const Fe = !!S && (_e.group_limited === !0 || !!_e.group_after);
        if (Fe && (_e = await e.work.boardRead(r.board_id, "query", { ...$e, sub_group_by: void 0 }), !y()))
          return;
        ht(_e);
        const We = zi(Jt(e.schema(), ie), _e, Fe ? void 0 : S), Ke = new Map(Me.map((g) => [g.id, g])), Ge = new Set(k.map((g) => g.id)), Ze = await Promise.all(We.map(async (g) => ({
          ...g,
          columns: await Promise.all(g.columns.map(async (v) => {
            const I = Ke.get(v.id);
            if (!I) return v;
            if (B.value.has(v.id) || P && !Ge.has(v.id)) return I;
            if (W || (v.items = Ei(v, I)), I.items.length <= Lt || v.count <= v.items.length) return v;
            const R = w.get(v.id) ?? 0, A = Ge.has(v.id) && R >= sn ? Li(C.get(v.id), R, I.items.length) : void 0, le = I.items.findIndex((x) => x.id === v.items.at(-1)?.id) + 1, oe = rn(v.items, I.items.slice(le || v.items.length), v.count);
            if (!A) return { ...v, items: oe, after: oe.length < v.count ? I.after : void 0 };
            const he = oe.findIndex((x) => x.id === A.cursor.id) + 1 || A.row, Se = Math.min(2 * bt, I.items.length - A.row), ge = ht(await e.work.boardRead(
              r.board_id,
              "query",
              Xt(pe, { ...v, after: A.cursor }, fe, Se)
            )), Re = rn([...oe.slice(0, he), ...ge.items ?? []], oe.slice(he + Se), v.count), $ = he + Se >= oe.length ? ge.after : I.after;
            return { ...v, items: Re, after: Re.length < v.count ? $ : void 0 };
          }))
        })));
        if (!y()) return;
        const f = new Map(o.value.flatMap((g) => g.columns.map((v) => [v.id, v])));
        o.value = Ze.map((g) => ({
          ...g,
          columns: g.columns.map((v) => {
            const I = f.get(v.id), R = I !== Ke.get(v.id) || d.value.get(v.id) === !0;
            return I && (R || B.value.has(v.id)) ? I : v;
          })
        })), u.value = Fe, Y = Math.max(Y, _e.as_of);
      }
      n.value = ie;
    } catch (ae) {
      y() && Ae(ae, W);
    } finally {
      y() && (p.value = !1);
    }
  }
  function Ce(M, W) {
    const Q = new Map(d.value);
    W === void 0 ? Q.delete(M) : Q.set(M, W), d.value = Q;
  }
  async function O(M) {
    if (d.value.get(M.id) === !0 || !M.after || !n.value) return;
    const W = F, Q = e.board().board_id, ke = M.after, r = Xt(Gt(n.value, a.value), M, Ee());
    Ce(M.id, !0);
    try {
      const h = ht(await e.work.boardRead(Q, "query", r));
      if (W !== F) return;
      const y = new Set(M.items.map((q) => q.id)), N = (h.items ?? []).filter((q) => !y.has(q.id));
      N.length && o.value.some((q) => q.columns.includes(M)) && C.set(M.id, [...C.get(M.id) ?? [], { row: M.items.length, cursor: ke }]), o.value = o.value.map((q) => ({
        ...q,
        columns: q.columns.map((U) => U === M ? {
          ...U,
          after: h.after,
          items: [...U.items, ...N]
        } : U)
      })), Y = Math.max(Y, h.as_of), Ce(M.id);
    } catch (h) {
      if (W !== F) return;
      Ce(M.id, h), rt(h) && Ae(h);
    }
  }
  function J(M, W) {
    const Q = w.get(M) ?? 0;
    return w.set(M, W), W >= sn && Math.floor(W / bt) !== Math.floor(Q / bt);
  }
  function me(M) {
    return M.length ? p.value ? !0 : o.value.some((W) => W.columns.some((Q) => M.includes(Q.id) && (Q.asOf ?? 0) < V)) : !1;
  }
  async function E(M) {
    const W = i.value;
    if (!(p.value || !W)) {
      if (M === 1) {
        if (!W.after) return;
        c.value = [...c.value.slice(0, l.value + 1), W.after];
      } else if (!l.value) return;
      await xe(void 0, l.value + M);
    }
  }
  return {
    context: L,
    lanes: o,
    backlog: i,
    backlogIndex: l,
    error: b,
    fetching: p,
    paging: d,
    subgroupLimited: u,
    visible: Z,
    held: B,
    select: Le,
    activate: de,
    refresh: xe,
    more: O,
    pageBacklog: E,
    visibleRow: J,
    visibleNeedsRefresh: me
  };
}
const Vi = ["aria-label"], ji = {
  key: 0,
  class: "kanban-view-notice",
  role: "status"
}, Wi = {
  key: 4,
  class: "kanban-board-pane"
}, Di = /* @__PURE__ */ ze({
  __name: "KanbanViews",
  props: {
    board: {},
    schema: {},
    route: {},
    work: {},
    compact: { type: Boolean },
    filterHost: {},
    openIssueState: {},
    revalidate: { type: Function },
    invalidate: {},
    firstView: {},
    readView: { type: Function },
    sequence: {},
    fieldControl: {},
    usePrincipalNames: { type: Function }
  },
  emits: ["openIssue", "prefetchIssue", "cancelPrefetch", "moveForm", "accessLost"],
  setup(e, { expose: t, emit: a }) {
    const n = Qe(() => import("./BacklogEditor-D2AU1-zo.js")), o = Qe(() => import("./BacklogTable-BkHBKEXy.js")), i = e, c = a, l = ue([]), b = /* @__PURE__ */ new Map(), p = z(""), u = z(), d = z(), L = z(), _ = ue(), Z = ue(/* @__PURE__ */ new Set()), B = ue(), C = ue(), w = ue(), F = X(() => i.board.access.read && i.board.access.write), Y = X(() => Vt(i.schema.extensions, i.board.access)), V = Ni({
      board: () => i.board,
      schema: () => i.schema,
      tab: () => i.route.tab,
      work: i.work,
      firstView: i.firstView,
      readView: () => i.readView,
      accessLost: () => {
        w.value = void 0, C.value = void 0, c("accessLost"), M(void 0, !0);
      }
    }), { context: Te, lanes: ce, backlog: re, backlogIndex: Ae, error: we, fetching: Pe, paging: Le, subgroupLimited: Ee } = V, de = X(() => ce.value.find((k) => k.id === p.value) ?? ce.value[0]), xe = X((k) => {
      if (!i.board.access.read) return;
      const S = i.schema.generation;
      if (i.route.tab !== "board") return k?.generation === S ? k : void 0;
      if (de.value) return { generation: S, lane: de.value, context: Te.value, paging: Le.value };
    }), Ce = X(() => ce.value.some((k) => k.columns.some((S) => S.count > 0))), O = X((k) => {
      if (i.route.tab !== "board" || !ce.value.length || l.value.length) return k;
      const S = new Map(Te.value.statuses.map(($e) => [$e.id, $n($e)]));
      let P = 0, D = 0, be = 0;
      for (const { columns: $e } of ce.value)
        for (const { count: _e, state: Fe } of $e) {
          const We = S.get(Fe);
          We !== "success" && (P += _e), We === "info" && (D += _e), We === "danger" && (be += _e);
        }
      return `${P.toLocaleString()} open · ${D.toLocaleString()} in progress · ${be.toLocaleString()} blocked`;
    }), J = i.usePrincipalNames?.(() => ((i.route.tab === "backlog" ? re.value?.items : de.value?.columns.filter((S) => V.visible.value.includes(S.id)).flatMap((S) => S.items)) ?? []).map((S) => Rt(S.values.assignee)));
    let me = !0;
    it(() => {
      me = !1;
    });
    let E;
    function M(k, S = !1) {
      (i.invalidate ?? E?.invalidate)?.(k, S);
    }
    t({ refresh: V.refresh, boardSummary: O }), se(() => i.board.board_id, (k, S, P) => {
      if (i.invalidate) return;
      const D = xn(async ($e) => {
        $e.revalidate && await i.revalidate?.(), me && i.board.board_id === k && await V.refresh($e);
      });
      E = D;
      const be = Sn(k, D);
      D.invalidate(), P(() => {
        be(), D.stop(), E === D && (E = void 0);
      });
    }, { immediate: !0, flush: "sync" });
    let W = !1;
    Jn(() => {
      W = !0;
    }), Gn(() => {
      W && (W = !1, M());
    });
    let Q = !1;
    vn(() => {
      Q && !i.invalidate && M(void 0, !0), Q = !0;
    }), se([() => i.board.board_id, () => i.schema.generation], () => {
      b.clear(), l.value = [], p.value = "";
    }), se(() => i.route.tab, (k) => {
      l.value = b.get(k) ?? [], w.value = void 0, B.value = void 0, C.value = void 0, V.activate(i.sequence);
    }, { immediate: !0 }), se(() => i.schema.generation, () => M()), se(() => i.board.access.write, (k) => {
      k || (w.value = void 0, C.value = void 0);
    }), se(Y, (k) => {
      const S = new Set(k.map((D) => D.id)), P = l.value.filter((D) => !D.id.includes(":") || S.has(D.id));
      P.length !== l.value.length && ke(P);
    });
    function ke(k) {
      b.set(i.route.tab, k), l.value = k, V.select(k.map((S) => S.selection)), V.activate(i.sequence);
    }
    function r(k) {
      const S = typeof k.state == "string" ? k.state : void 0;
      _.value = { item: k.id, status: S }, c("openIssue", k, q(k));
    }
    function h(k) {
      if (i.route.tab !== "board") return;
      const S = V.visible.value;
      V.visible.value = k, S.length && V.visibleNeedsRefresh(k.filter((P) => !S.includes(P))) && M();
    }
    function y(k) {
      const S = V.held.value;
      S.size === k.length && k.every((P) => S.has(P)) || (V.held.value = new Set(k), S.size && !k.length && M());
    }
    function N(k, S) {
      i.route.tab === "board" && V.visibleRow(k, S) && M();
    }
    se(() => i.route.issue, async (k, S) => {
      if (k || !S) return;
      const P = _.value ?? { item: S };
      await He(), i.route.tab === "board" && d.value?.restore(P.item, P.status), i.route.tab === "backlog" && L.value?.restore(P.item);
    });
    function q(k) {
      return J?.(Rt(k.values.assignee));
    }
    async function U(k) {
      const S = await Aa(i.work, i.board.board_id, k, ["transitions"]), P = Te.value.itemTypes.find((be) => be.id === S.item.type)?.process, D = Te.value.definitions.find((be) => be.id === P)?.transitions;
      return { ...S, transitions: S.transitions?.filter((be) => !D?.some(($e) => $e.id === be.id && $e.preparer)) };
    }
    function ae(k, S) {
      const P = Te.value.itemTypes.find((D) => D.id === k.type)?.process;
      return Te.value.definitions.find((D) => D.id === P)?.states.find((D) => D.id === S)?.require;
    }
    async function ie(k) {
      if (!F.value) return [];
      const S = await U(k.id);
      return !S.access.write || S.item.state !== k.state ? [] : [...new Set((S.transitions ?? []).filter((P) => an(
        S,
        { item: k.id, source: String(S.item.state), target: P.to },
        ae(k, P.to)
      )).map((P) => P.to))];
    }
    function pe(k, S) {
      const P = new Set(Z.value);
      S ? P.add(k) : P.delete(k), Z.value = P;
    }
    async function fe(k) {
      if (!F.value || Z.value.has(k.item) || C.value) return { status: "rejected" };
      const S = i.board.board_id;
      pe(k.item, !0), B.value = void 0;
      try {
        const P = await U(k.item);
        if (!me || i.board.board_id !== S || !F.value) return { status: "rejected" };
        const D = an(P, k, ae(P.item, k.target));
        if (!D) throw new Error("Work does not currently allow this move. Check the issue’s status and required fields.");
        if (D.required.length)
          return _.value = { item: k.item, status: k.source }, c("moveForm", { detail: P, plan: D }), { status: "fields" };
        const be = await ve(on(D.operations));
        if (be) return { status: "applied", sequence: be.seq ?? be.as_of };
      } catch (P) {
        i.board.board_id === S && (B.value = P);
      } finally {
        pe(k.item, !1);
      }
      return { status: "rejected" };
    }
    async function ve(k) {
      if (!F.value || C.value && C.value !== k) return;
      const S = k.ops[0].item, P = i.board.board_id;
      B.value = void 0, pe(S, !0);
      try {
        const D = await Oi(i.work, P, k);
        return !me || i.board.board_id !== P ? void 0 : (C.value = void 0, w.value = void 0, M(D.seq ?? D.as_of), D);
      } catch (D) {
        if (!me || i.board.board_id !== P) return;
        D instanceof Ue && D.retryable ? (C.value = k, await V.refresh()) : (C.value = void 0, rt(D) && M(void 0, !0)), B.value = D;
      } finally {
        pe(S, !1);
      }
    }
    function Ve(k) {
      !F.value || C.value || (B.value = void 0, w.value = k);
    }
    function Me(k) {
      k.length && ve(on(k));
    }
    return (k, S) => e.board.access.read ? vt((m(), T("section", {
      key: 0,
      class: "kanban-views",
      "aria-label": e.route.tab === "board" ? "Board" : "Backlog view"
    }, [
      vt(ee("div", {
        ref_key: "statusHost",
        ref: u,
        class: "kanban-status-host"
      }, null, 512), [
        [gt, e.route.tab === "board"]
      ]),
      e.route.tab === "board" || e.route.tab === "backlog" ? (m(), G(Bi, {
        key: 0,
        board: e.board.board_id,
        context: s(Te),
        placements: Y.value,
        selection: l.value,
        control: e.filterHost,
        onApply: ke
      }, null, 8, ["board", "context", "placements", "selection", "control"])) : H("", !0),
      s(we) || B.value && !w.value ? (m(), T("div", {
        key: 1,
        class: Xe(["kx-notice error kanban-view-notice", { "kanban-move-notice": e.route.tab === "board" && !s(we) }]),
        role: "alert"
      }, [
        K(s(Oe), {
          icon: "tabler:alert-circle",
          "aria-hidden": "true"
        }),
        ee("span", null, ye(s(lt)(s(we) || B.value).message), 1),
        s(we) ? (m(), G(s(Be), {
          key: 0,
          label: "Retry",
          text: "",
          size: "small",
          onClick: S[0] || (S[0] = (P) => M(void 0, !0))
        })) : H("", !0),
        C.value ? (m(), G(s(Be), {
          key: 1,
          label: "Retry write",
          text: "",
          size: "small",
          disabled: Z.value.size > 0,
          onClick: S[1] || (S[1] = (P) => ve(C.value))
        }, null, 8, ["disabled"])) : H("", !0),
        !s(we) && !C.value ? (m(), G(s(Be), {
          key: 2,
          text: "",
          rounded: "",
          size: "small",
          severity: "secondary",
          "aria-label": "Dismiss move message",
          onClick: S[2] || (S[2] = (P) => B.value = void 0)
        }, {
          icon: qe(() => [
            K(s(Oe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        })) : H("", !0)
      ], 2)) : H("", !0),
      s(Pe) && !de.value && !s(re) ? (m(), G(Mn, {
        key: 2,
        variant: e.route.tab === "board" ? "board" : "rows",
        label: "Loading issues…",
        compact: e.compact
      }, null, 8, ["variant", "compact"])) : H("", !0),
      e.route.tab === "board" && de.value ? (m(), T(Ie, { key: 3 }, [
        s(Ee) ? (m(), T("p", ji, "Work could not load the swimlanes. Showing status columns.")) : H("", !0),
        Ce.value ? H("", !0) : (m(), G(qt, {
          key: 1,
          icon: "tabler:layout-kanban",
          role: "status",
          title: l.value.length ? "No issues match these filters." : "No issues on this board."
        }, null, 8, ["title"])),
        s(ce).length > 1 ? (m(), G(Ft, {
          key: 2,
          to: u.value,
          disabled: !u.value
        }, [
          K(s(wt), {
            "model-value": de.value.id,
            options: s(ce),
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Swimlane",
            size: "small",
            "onUpdate:modelValue": S[3] || (S[3] = (P) => p.value = P)
          }, null, 8, ["model-value", "options"])
        ], 8, ["to", "disabled"])) : H("", !0)
      ], 64)) : H("", !0),
      xe.value ? vt((m(), T("div", Wi, [
        (m(), G(qi, {
          ref_key: "boardViewport",
          ref: d,
          key: xe.value.lane.id,
          active: e.route.tab === "board",
          columns: xe.value.lane.columns,
          context: xe.value.context,
          placements: Y.value,
          writable: F.value,
          compact: e.compact,
          "pending-ids": Z.value,
          paging: xe.value.paging,
          destinations: ie,
          person: q,
          move: fe,
          "open-issue-state": e.openIssueState,
          "status-host": u.value,
          frozen: !!e.route.issue,
          onVisible: h,
          onHold: y,
          onWindow: N,
          onOpen: r,
          onMore: s(V).more,
          onPrefetch: S[4] || (S[4] = (P) => c("prefetchIssue", P)),
          onCancelPrefetch: S[5] || (S[5] = (P) => c("cancelPrefetch"))
        }, null, 8, ["active", "columns", "context", "placements", "writable", "compact", "pending-ids", "paging", "open-issue-state", "status-host", "frozen", "onMore"]))
      ], 512)), [
        [gt, e.route.tab === "board"]
      ]) : H("", !0),
      (m(), G(_t, { max: 1 }, [
        e.route.tab === "backlog" && s(re) ? (m(), G(s(o), {
          key: 0,
          ref_key: "backlogTable",
          ref: L,
          page: s(re),
          "page-index": s(Ae),
          context: s(Te),
          writable: F.value,
          "can-edit": !!e.fieldControl,
          fetching: s(Pe),
          person: q,
          "pending-ids": Z.value,
          onOpen: r,
          onPage: s(V).pageBacklog,
          onEdit: Ve
        }, {
          empty: qe(() => [
            K(qt, {
              icon: "tabler:list-details",
              role: "status",
              title: l.value.length ? "No issues match these filters." : "No issues in the backlog."
            }, null, 8, ["title"])
          ]),
          _: 1
        }, 8, ["page", "page-index", "context", "writable", "can-edit", "fetching", "pending-ids", "onPage"])) : H("", !0)
      ], 1024)),
      w.value && F.value && e.fieldControl ? (m(), G(s(n), {
        key: w.value.id,
        board: e.board.board_id,
        work: e.work,
        item: w.value,
        fields: s(Te).fields,
        "field-control": e.fieldControl,
        pending: Z.value.has(w.value.id),
        locked: !!C.value,
        "mutation-error": B.value,
        onClose: S[6] || (S[6] = (P) => w.value = void 0),
        onApply: Me,
        onRetry: S[7] || (S[7] = (P) => C.value && ve(C.value))
      }, null, 8, ["board", "work", "item", "fields", "field-control", "pending", "locked", "mutation-error"])) : H("", !0)
    ], 8, Vi)), [
      [gt, e.route.tab === "board" || e.route.tab === "backlog"]
    ]) : H("", !0);
  }
}), Ui = /* @__PURE__ */ ze({
  __name: "DrawerExtensions",
  props: {
    board: {},
    item: {},
    placements: {}
  },
  setup(e) {
    const t = e, a = X(() => t.item && za(t.placements, t.item.type));
    return (n, o) => e.item && a.value ? (m(), T(Ie, { key: 0 }, [
      (m(!0), T(Ie, null, Ne(a.value.badges, (i) => (m(), G(yt, {
        key: i.id,
        placement: i,
        input: { item: s(Rn)(e.item) }
      }, null, 8, ["placement", "input"]))), 128)),
      (m(!0), T(Ie, null, Ne(a.value.panels, (i) => (m(), G(yt, {
        key: i.id,
        placement: i,
        input: { board: e.board, item: e.item.id }
      }, null, 8, ["placement", "input"]))), 128))
    ], 64)) : H("", !0);
  }
}), ln = "/work-kanban", Hi = /* @__PURE__ */ new Set(["board", "issue"]), Ki = /^[a-z][a-z0-9_-]*$/;
function un(e) {
  if (e)
    try {
      const t = decodeURIComponent(e);
      if (t !== "." && t !== ".." && !/[/\\\s?#]/u.test(t)) return t;
    } catch {
      return;
    }
}
function Ji(e) {
  if (!e) return { tab: "board" };
  const [t, a, ...n] = e.split("/"), o = un(a);
  if (t !== "board" || !o) return;
  const i = n[0], c = i && !Hi.has(i) && Ki.test(i) ? i : "board", l = c === "board" ? n : n.slice(1);
  if (!l.length) return { board: o, tab: c };
  const b = un(l[1]);
  if (l.length === 2 && l[0] === "issue" && b) return { board: o, tab: c, issue: b };
}
function tt({ board: e, tab: t, issue: a }) {
  if (!e) return "";
  const n = "board/" + encodeURIComponent(e), o = t === "board" ? n : n + "/" + t;
  return a ? o + "/issue/" + encodeURIComponent(a) : o;
}
function cn(e, t) {
  return tt({ board: e, tab: "board", issue: t });
}
function dn(e, t) {
  const a = Ji(e);
  return a?.issue && a.tab === "board" && t && t.board === a.board ? { ...a, tab: t.tab } : a;
}
function fn(e, t, a) {
  return { board: t, tab: a.includes(e.tab) ? e.tab : "board" };
}
function Gi(e) {
  const t = tt({ board: e.board, tab: e.tab });
  return { path: t, back: { within: t } };
}
const Yi = {
  class: "kanban-glyph-sprite",
  "aria-hidden": "true",
  focusable: "false"
}, Xi = ["id"], Zi = /* @__PURE__ */ ze({
  __name: "GlyphSprite",
  setup(e) {
    return (t, a) => (m(), T("svg", Yi, [
      (m(!0), T(Ie, null, Ne(s(Wa), (n) => (m(), T("symbol", {
        id: s(Bn)(n),
        key: n,
        viewBox: "0 0 24 24"
      }, [
        K(s(Oe), {
          icon: n,
          width: "24",
          height: "24"
        }, null, 8, ["icon"])
      ], 8, Xi))), 128))
    ]));
  }
}), Qi = {
  key: 0,
  class: "kx-system-tab-count"
}, eo = /* @__PURE__ */ ze({
  __name: "SystemTabs",
  props: {
    value: {},
    label: {},
    items: {}
  },
  emits: ["update:value"],
  setup(e) {
    return (t, a) => (m(), G(s(ea), {
      class: "kx-system-tabs",
      "data-kx-separator": "surface",
      value: e.value,
      "onUpdate:value": a[0] || (a[0] = (n) => t.$emit("update:value", String(n)))
    }, {
      default: qe(() => [
        K(s(Qn), {
          pt: { tabList: { "aria-label": e.label } }
        }, {
          default: qe(() => [
            (m(!0), T(Ie, null, Ne(e.items, (n) => (m(), G(s(Zn), pn({
              key: n.value,
              value: n.value
            }, { ref_for: !0 }, n.controls ? { "aria-controls": n.controls } : {}), {
              default: qe(() => [
                nt(ye(n.label), 1),
                n.count !== void 0 ? (m(), T("b", Qi, ye(n.count), 1)) : H("", !0)
              ]),
              _: 2
            }, 1040, ["value"]))), 128))
          ]),
          _: 1
        }, 8, ["pt"])
      ]),
      _: 1
    }, 8, ["value"]));
  }
}), to = { class: "kanban-chrome" }, no = { class: "kx-head kanban-head" }, ao = { class: "kx-head-icon" }, io = { class: "kx-head-text" }, oo = { class: "kanban-board-picker-actions" }, so = {
  key: 0,
  role: "alert"
}, ro = ["title"], lo = { class: "kx-head-actions kanban-actions" }, uo = /* @__PURE__ */ ze({
  __name: "BoardShell",
  props: {
    boards: {},
    active: {},
    summary: {},
    tab: {},
    tabs: {},
    panel: {},
    hasMore: { type: Boolean },
    paging: { type: Boolean },
    pageError: {},
    issueOpen: { type: Boolean },
    compact: { type: Boolean },
    refreshing: { type: Boolean }
  },
  emits: ["select", "loadMore", "create", "copy", "tab", "density", "refresh"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = z(), i = z(!1);
    se(() => a.refreshing, (d, L, _) => {
      if (i.value = !1, !d) return;
      const Z = setTimeout(() => {
        i.value = !0;
      }, 200);
      _(() => clearTimeout(Z));
    }, { immediate: !0 });
    const c = X(() => a.summary ?? "Track and plan issues."), l = {
      label: { class: "kanban-picker-title" },
      pcFilter: { root: { "aria-label": "Search boards" } },
      overlay: { class: "kanban-picker-overlay" },
      listContainer: { class: "kanban-picker-list" }
    };
    function b() {
      o.value?.hide(), n("create");
    }
    function p(d) {
      o.value?.hide(), n("copy", d);
    }
    function u(d) {
      a.tabs.some((L) => L.value === d) && n("tab", d);
    }
    return (d, L) => (m(), T("div", to, [
      ee("header", no, [
        ee("div", ao, [
          K(s(Oe), {
            icon: "tabler:layout-kanban",
            "aria-hidden": "true"
          })
        ]),
        ee("div", io, [
          L[6] || (L[6] = ee("h1", { class: "kanban-visually-hidden" }, "Kanban", -1)),
          K(s(wt), {
            ref_key: "picker",
            ref: o,
            "append-to": "self",
            class: "kanban-board-picker",
            filter: "",
            pt: l,
            "filter-placeholder": "Search boards",
            "model-value": e.active?.board_id,
            options: e.boards,
            "option-label": "title",
            "option-value": "board_id",
            placeholder: "Select a board",
            "aria-label": "Board switcher",
            title: e.active?.title,
            "empty-message": "No boards",
            "empty-filter-message": "No matching boards on loaded pages",
            "onUpdate:modelValue": L[3] || (L[3] = (_) => typeof _ == "string" && n("select", _))
          }, {
            dropdownicon: qe(() => [
              K(s(Oe), {
                icon: "tabler:selector",
                "aria-hidden": "true"
              })
            ]),
            footer: qe(() => [
              ee("div", oo, [
                e.pageError ? (m(), T("small", so, ye(e.pageError), 1)) : H("", !0),
                e.hasMore ? (m(), G(s(Be), {
                  key: 1,
                  type: "button",
                  size: "small",
                  text: "",
                  loading: e.paging,
                  label: e.pageError ? "Retry loading boards" : "Load more boards",
                  onClick: L[0] || (L[0] = ft((_) => n("loadMore"), ["stop"]))
                }, null, 8, ["loading", "label"])) : H("", !0),
                K(s(Be), {
                  type: "button",
                  size: "small",
                  text: "",
                  label: "New board",
                  onClick: ft(b, ["stop"])
                }, {
                  icon: qe(() => [
                    K(s(Oe), {
                      icon: "tabler:plus",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                e.active ? (m(), G(s(Be), {
                  key: 2,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy board link",
                  onClick: L[1] || (L[1] = ft((_) => p("board"), ["stop"]))
                }, {
                  icon: qe(() => [
                    K(s(Oe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : H("", !0),
                e.issueOpen ? (m(), G(s(Be), {
                  key: 3,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy issue link",
                  onClick: L[2] || (L[2] = ft((_) => p("issue"), ["stop"]))
                }, {
                  icon: qe(() => [
                    K(s(Oe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : H("", !0)
              ])
            ]),
            _: 1
          }, 8, ["model-value", "options", "title"]),
          ee("p", {
            class: "kx-head-sub",
            title: c.value
          }, ye(c.value), 9, ro)
        ]),
        ee("div", lo, [
          e.active && e.tab === "board" ? (m(), G(s(Be), {
            key: 0,
            class: "kanban-icon-action",
            type: "button",
            text: "",
            severity: "secondary",
            "aria-label": "Compact card density",
            "aria-pressed": e.compact,
            title: e.compact ? "Show standard cards" : "Show compact cards",
            onClick: L[4] || (L[4] = (_) => n("density"))
          }, {
            icon: qe(({ class: _ }) => [
              K(s(Oe), {
                icon: e.compact ? "tabler:layout-list" : "tabler:layout-rows",
                class: Xe(_),
                "aria-hidden": "true"
              }, null, 8, ["icon", "class"])
            ]),
            _: 1
          }, 8, ["aria-pressed", "title"])) : H("", !0),
          Tt(d.$slots, "filters"),
          e.active ? (m(), G(s(Be), {
            key: 1,
            type: "button",
            text: "",
            severity: "secondary",
            class: "kanban-icon-action",
            "aria-label": "Refresh issues",
            title: "Refresh issues",
            loading: i.value,
            disabled: e.refreshing,
            onClick: L[5] || (L[5] = (_) => n("refresh"))
          }, {
            icon: qe(({ class: _ }) => [
              K(s(Oe), {
                icon: "tabler:refresh",
                class: Xe(_),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["loading", "disabled"])) : H("", !0),
          Tt(d.$slots, "create-issue")
        ])
      ]),
      K(eo, {
        class: "kanban-tabs",
        value: e.tab ?? "",
        label: "Work views",
        items: a.tabs.map((_) => ({ ..._, controls: e.panel })),
        "onUpdate:value": u
      }, null, 8, ["value", "items"])
    ]));
  }
});
class Ct {
  constructor(t) {
    this.page = t;
  }
  rows = /* @__PURE__ */ new Map();
  cursors = /* @__PURE__ */ new Set();
  pending;
  next;
  started = !1;
  get boards() {
    return Array.from(this.rows.values());
  }
  get hasMore() {
    return !this.started || this.next !== void 0;
  }
  remove(t) {
    this.rows.delete(t);
  }
  loadMore() {
    return this.pending ? this.pending : this.hasMore ? (this.pending = this.page(this.next).then(({ boards: t, next: a }) => {
      if (a !== void 0 && this.cursors.has(a)) throw new Error("Work returned a repeated board page. Try again.");
      for (const n of t)
        n.access.read ? this.rows.set(n.board_id, n) : this.rows.delete(n.board_id);
      a !== void 0 && this.cursors.add(a), this.next = a, this.started = !0;
    }).finally(() => {
      this.pending = void 0;
    }), this.pending) : Promise.resolve();
  }
  async resolve(t) {
    if (this.started || await this.loadMore(), t === void 0) return this.boards[0];
    for (; !this.rows.has(t) && this.hasMore; ) await this.loadMore();
    return this.rows.get(t);
  }
}
const En = ["board", "backlog"], co = /* @__PURE__ */ new Set([...En, "issue"]);
function kt(e) {
  return e.target.slice(6);
}
function Fn(e, t) {
  if (!t) return [];
  const a = new Set(e?.plugins?.filter((n) => n.active).map((n) => n.plugin));
  return Vt(e?.extensions, t).filter((n) => n.slot === "board_panel" && a.has(n.plugin) && !co.has(kt(n)));
}
function It(e, t) {
  const a = [...En, ...Fn(e, t).map(kt)];
  return !a.includes("search") && e?.plugins?.some((n) => n.active && n.plugin === ra) && a.push("search"), a;
}
const fo = 3;
function vo(e, t, a, n) {
  let o = new Ct(t.boards), i, c;
  const l = zt(), b = ue([]), p = ue(), u = ue(), d = ue(), L = ue(), _ = z(!1), Z = ue(), B = z(!1), C = z(!1), w = ue(), F = z(!0), Y = X(() => It(u.value, p.value?.access)), V = /* @__PURE__ */ new Map();
  function Te() {
    const O = p.value?.board_id;
    if (!(!O || !u.value))
      for (V.delete(O), V.set(O, { board: p.value, schema: u.value, readView: d.value }); V.size > fo; ) V.delete(V.keys().next().value);
  }
  function ce() {
    b.value = o.boards, F.value = o.hasMore;
  }
  function re(O) {
    c !== O && (i?.(), c = O, i = O ? n(O, () => we(!0, O)) : void 0);
  }
  function Ae() {
    p.value = void 0, u.value = void 0, d.value = void 0, L.value = void 0, re();
  }
  async function we(O = !1, J) {
    const me = e.value, E = l();
    if (!me) {
      Ae();
      return;
    }
    const M = J ?? me.board, W = M !== p.value?.board_id || !p.value, Q = W && !O && M ? V.get(M) : void 0;
    W && (Te(), Ae()), Q && (p.value = Q.board, u.value = Q.schema, d.value = Q.readView, re(Q.board.board_id), me.board !== Q.board.board_id && a({ path: tt(fn(me, Q.board.board_id, It(Q.schema, Q.board.access))) })), B.value = !1, Z.value = void 0, _.value = !0;
    const ke = O ? new Ct(t.boards) : o;
    let r;
    const h = me.tab === "board" ? "board" : me.tab === "backlog" ? "backlog" : void 0, y = ke.resolve(M);
    function N(ie, pe) {
      if (!W || Q || !h) return;
      const fe = pe(Tn(h)), ve = fe.then((Ve) => {
        if (E() && e.value?.tab === h) return Ra(t, h, Ve);
      });
      return fe.catch(() => {
      }), ve.catch(() => {
      }), { board: ie, tab: h, view: fe, page: ve };
    }
    const q = M ? t.schema(M) : void 0, U = M && (W && !Q || O) ? At(t, M) : void 0, ae = M && U ? N(M, U) : void 0;
    q?.catch(() => {
    });
    try {
      if (r = await y, !E()) return;
      if (o = ke, ce(), !r) {
        M && V.delete(M), Ae(), B.value = !!M;
        return;
      }
      if (r.status && r.status !== "ready") {
        re(), p.value = r, u.value = void 0, d.value = void 0;
        return;
      }
      const ie = q ?? t.schema(r.board_id), pe = U ?? (W && !Q || O ? At(t, r.board_id) : d.value);
      L.value = ae ?? (pe && N(r.board_id, pe)), re(r.board_id);
      const fe = await ie;
      if (!E()) return;
      if (d.value = pe, p.value = r, u.value = fe, !Q && (!me.board || J && me.board !== r.board_id)) {
        const ve = fn(me, r.board_id, It(fe, r.access));
        a({ path: tt(ve) });
      }
    } catch (ie) {
      if (!E()) return;
      rt(ie) ? (M && V.delete(M), Ae(), r && ie instanceof Ue && ie.status !== 401 ? o.remove(r.board_id) : o = new Ct(t.boards), ce(), B.value = !0) : Z.value = ie;
    } finally {
      E() && (_.value = !1);
    }
  }
  async function Pe() {
    if (C.value) return;
    const O = o;
    C.value = !0, w.value = void 0;
    try {
      await O.loadMore(), o === O && ce();
    } catch (J) {
      o === O && (w.value = J);
    } finally {
      C.value = !1;
    }
  }
  se([() => e.value?.board, () => !!e.value], ([O, J]) => {
    (!J || !p.value || O !== p.value.board_id) && we();
  }, { immediate: !0 }), it(() => {
    l(), i?.();
  });
  function Le(O) {
    !p.value || !Y.value.includes(O) || a({ path: tt({ board: p.value.board_id, tab: O }) });
  }
  function Ee(O, J = p.value?.board_id) {
    J && e.value && a({ path: cn(J, O) });
  }
  let de;
  se(e, (O, J) => {
    de = J;
  }, { flush: "sync" });
  function xe() {
    const O = e.value;
    if (!O?.issue) return;
    const J = Gi(O);
    a(de && !de.issue && tt(de) === J.path ? J : { path: J.path });
  }
  function Ce() {
    const O = p.value, J = e.value;
    if (!O || !J) return;
    const me = { ...J, board: O.board_id };
    return {
      board: `${ln}/${tt({ ...me, issue: void 0 })}`,
      issue: me.issue ? `${ln}/${cn(O.board_id, me.issue)}` : void 0
    };
  }
  return {
    boards: b,
    board: p,
    schema: u,
    firstView: L,
    readView: d,
    allowedTabs: Y,
    loading: _,
    error: Z,
    missing: B,
    paging: C,
    pagingError: w,
    hasMore: F,
    refresh: we,
    loadMore: Pe,
    openTab: Le,
    openIssue: Ee,
    closeIssue: xe,
    links: Ce,
    select: (O) => O !== p.value?.board_id ? we(!1, O) : void 0,
    created: (O) => we(!0, O)
  };
}
const bo = ["data-issue-full", "data-issue-open"], mo = ["inert"], po = ["id", "aria-label"], ho = {
  key: 0,
  class: "kanban-copy-status",
  role: "status"
}, go = {
  key: 1,
  class: "kanban-notice kx-notice error",
  role: "alert"
}, yo = {
  key: 2,
  class: "kanban-notice",
  role: "status"
}, ko = {
  key: 3,
  class: "kanban-notice",
  role: "status"
}, wo = {
  key: 4,
  class: "kanban-views"
}, xo = {
  key: 5,
  class: "kanban-notice",
  role: "status"
}, So = {
  key: 0,
  class: "kanban-notice",
  role: "status"
}, Mo = {
  key: 0,
  class: "kanban-visually-hidden",
  role: "status"
}, $o = /* @__PURE__ */ ze({
  __name: "KanbanPage",
  setup(e) {
    const t = Qe(() => import("./CreateIssue-CuIuPwh-.js")), a = Qe(() => import("./FieldControl-DMUcDois.js")), n = () => import("./IssueDrawer-DNJJGZ9u.js"), o = Qe(n), i = Qe(() => import("./NewBoardDialog-BUCKx9wj.js")), c = Qe(() => import("./SearchPanel-B6L35hpd.js")), l = zn(), b = Et(), p = Nn(), u = z(), d = X(($) => {
      const x = dn(u.value ?? l.value.route, $);
      return x?.board === $?.board && x?.tab === $?.tab && x?.issue === $?.issue ? $ : x;
    });
    se(() => l.value.route, () => {
      u.value = void 0;
    }, { flush: "sync" });
    function L($) {
      const x = dn($.path, d.value);
      x?.board && (x.board === d.value?.board || x.board === E.value?.board_id) && (u.value = $.path), p("navigate", $);
    }
    const _ = la(($) => hn.request($)), Z = z(!1), B = z(!1), C = z(!1), w = z(), F = z(""), Y = z(!1), V = z(!1), Te = z(), ce = z(), re = z(), Ae = z(), we = z(), Pe = z(), Le = X(() => {
      const $ = Pe.value?.openedItem;
      return $?.id === d.value?.issue ? $?.state : void 0;
    }), Ee = z(), de = z(), xe = ue(), Ce = X(() => xe.value?.item === d.value?.issue ? xe.value?.plan : void 0);
    let O;
    const J = vo(d, _, L, ($, x) => {
      const j = xn(async (te) => {
        if (te.revalidate && (await x(), await He()), O !== j || !ae.value) return;
        const De = Math.max(
          de.value ?? 0,
          te.minSeq ?? 0,
          te.revalidate ? M.value?.as_of ?? 0 : 0
        ) || void 0;
        te.revalidate && de.value === De && Pe.value?.refresh(De), de.value = De, await we.value?.refresh({ ...te, minSeq: De });
      });
      O = j;
      const ne = Sn($, j);
      return () => {
        ne(), j.stop(), O === j && (O = void 0, de.value = void 0, xe.value = void 0);
      };
    }), { boards: me, board: E, schema: M, firstView: W, readView: Q, allowedTabs: ke, loading: r, error: h, missing: y, hasMore: N, paging: q, pagingError: U } = J, ae = X(() => !!d.value && E.value?.board_id === d.value.board && !!M.value), ie = X(() => d.value && !ke.value.includes(d.value.tab) ? d.value.tab : void 0), pe = z(), fe = X(() => ae.value && (d.value?.issue || pe.value === E.value?.board_id) ? E.value?.board_id : void 0), ve = ue(), Ve = X(() => ve.value?.board === d.value?.board && ve.value?.item.id === d.value?.issue ? ve.value : void 0);
    let Me, k;
    function S() {
      clearTimeout(k), k = void 0;
    }
    function P($) {
      if (S(), d.value?.issue) return;
      const x = E.value?.board_id;
      n().catch(() => {
      }), k = setTimeout(() => D($, x), 80);
    }
    it(S), se(() => d.value?.tab, S);
    function D($, x = E.value?.board_id) {
      if (!x || x !== E.value?.board_id) return;
      const j = E.value.access.write;
      if (Me?.board === x && Me.issue === $ && Me.writable === j && Me.sequence === de.value) return;
      const ne = pa(_, x, $, j, de.value), te = { board: x, issue: $, writable: j, sequence: de.value, result: ne };
      Me = te, ne.catch(() => {
        Me === te && (Me = void 0);
      });
    }
    function be($, x, j, ne) {
      const te = Me;
      if (te?.board === $ && te.issue === x && te.writable === j && te.sequence === ne)
        return te.result;
    }
    function $e($, x) {
      S(), D($, x), J.openIssue($, x);
    }
    function _e($, x) {
      E.value && (ve.value = { board: E.value.board_id, item: $, assignee: x }), $e($.id);
    }
    se([fe, () => d.value?.issue], ([$, x]) => {
      $ && x ? D(x, $) : (S(), ve.value = void 0);
    }, { flush: "sync" }), se(() => E.value?.board_id, () => {
      Me = void 0;
    }), se(() => ae.value && E.value?.board_id, ($, x, j) => {
      if (!$) return;
      const ne = re.value?.ownerDocument.defaultView;
      if (!ne?.requestIdleCallback) return;
      let te = 0, De = !0;
      const je = ne.requestAnimationFrame(() => {
        te = ne.requestIdleCallback(() => {
          n().then(() => {
            De && (pe.value = $);
          }, () => {
          });
        }, { timeout: 600 });
      });
      j(() => {
        De = !1, ne.cancelAnimationFrame(je), ne.cancelIdleCallback(te);
      });
    });
    const Fe = /* @__PURE__ */ new Map();
    se(() => E.value?.board_id, () => Fe.clear()), ma({
      board: X(() => E.value?.board_id),
      schema: M,
      resolve($) {
        const x = E.value?.board_id;
        if (!x) return Promise.reject(new Error("No board is open."));
        let j = Fe.get($);
        return j || (j = _.boardRead(x, "get", { item: { key: $ } }).then((ne) => ne.item.id), j.catch(() => Fe.delete($)), Fe.set($, j)), j;
      }
    });
    const We = X(() => E.value ? Vt(M.value?.extensions, E.value.access) : []), Ke = X(() => Fn(M.value, E.value?.access)), Ge = X(() => Ke.value.find(($) => kt($) === d.value?.tab)), Ze = { board: "Board", backlog: "Backlog", search: "Search" }, f = X(() => ke.value.map(($) => ({
      value: $,
      label: Ze[$] ?? Ke.value.find((x) => kt(x) === $)?.title ?? $
    })));
    se(d, () => {
      V.value = !1, F.value = "";
    }), se(() => d.value?.issue, ($) => {
      $ !== xe.value?.item && (xe.value = void 0);
    });
    let g;
    se(() => d.value?.issue, ($, x) => {
      if ($ && !x) {
        const j = re.value?.getRootNode(), ne = j instanceof ShadowRoot || j instanceof Document ? j.activeElement : void 0;
        ne instanceof HTMLElement && re.value?.contains(ne) && (g = ne);
      } else if (!$) {
        const j = g;
        g = void 0, He(() => {
          j?.isConnected && j.focus({ preventScroll: !0 });
        });
      }
    }, { flush: "sync" }), se(() => E.value?.board_id, () => {
      C.value = !1, w.value = void 0;
    });
    let v = !1;
    vn(() => {
      v && (O ? I(void 0, !0) : J.refresh(!0)), v = !0;
    });
    function I($, x = !1) {
      O?.invalidate($, x);
    }
    function R() {
      O ? I(void 0, !0) : J.refresh(!0), Ee.value?.refresh();
    }
    function A($) {
      rt($) && I(void 0, !0);
    }
    function le({ detail: $, plan: x }) {
      xe.value = { item: $.item.id, plan: x }, _e($.item);
    }
    function oe($) {
      const { id: x, key: j, type: ne, state: te, version: De } = $;
      return { id: x, key: j, type: ne, state: te, version: De, values: { title: ua($) } };
    }
    function he($, x) {
      I(x), $e($);
    }
    function Se() {
      w.value = E.value?.board_id, C.value = !0;
    }
    function ge() {
      B.value = !0, Z.value = !0;
    }
    async function Re($) {
      const x = J.links()?.[$];
      if (x)
        try {
          await navigator.clipboard.writeText(new URL(x, document.baseURI).href), F.value = $ === "board" ? "Board link copied." : "Issue link copied.";
        } catch {
          F.value = "Could not copy the link.";
        }
    }
    return ($, x) => (m(), T("section", {
      ref_key: "surface",
      ref: Te,
      class: "kanban-page",
      "aria-label": "Kanban",
      "data-issue-full": V.value,
      "data-issue-open": !!(Pe.value && d.value?.issue)
    }, [
      K(uo, {
        boards: s(me),
        active: s(E),
        summary: we.value?.boardSummary,
        tab: d.value?.tab,
        tabs: f.value,
        panel: s(b),
        "has-more": s(N),
        paging: s(q),
        "page-error": s(U) ? s(lt)(s(U)).message : void 0,
        "issue-open": !!d.value?.issue,
        compact: Y.value,
        refreshing: s(r),
        onSelect: s(J).select,
        onLoadMore: s(J).loadMore,
        onCreate: ge,
        onCopy: Re,
        onTab: s(J).openTab,
        onDensity: x[1] || (x[1] = (j) => Y.value = !Y.value),
        onRefresh: R
      }, bn({ _: 2 }, [
        ae.value && (d.value?.tab === "board" || d.value?.tab === "backlog") ? {
          name: "filters",
          fn: qe(() => [
            ee("div", {
              ref_key: "filterHost",
              ref: Ae,
              class: "kanban-filter-host"
            }, null, 512)
          ]),
          key: "0"
        } : void 0,
        ae.value && s(E) && s(M) && s(E).access.write ? {
          name: "create-issue",
          fn: qe(() => [
            K(s(Be), {
              type: "button",
              label: "Create issue",
              onClick: Se
            }, {
              icon: qe(({ class: j }) => [
                K(s(Oe), {
                  icon: "tabler:plus",
                  class: Xe(j),
                  "aria-hidden": "true"
                }, null, 8, ["class"])
              ]),
              _: 1
            }),
            w.value === s(E).board_id ? (m(), G(s(t), {
              visible: C.value,
              "onUpdate:visible": x[0] || (x[0] = (j) => C.value = j),
              key: s(E).board_id,
              board: s(E),
              schema: s(M),
              work: s(_),
              onCreated: he,
              onDenied: A
            }, null, 8, ["visible", "board", "schema", "work"])) : H("", !0)
          ]),
          key: "1"
        } : void 0
      ]), 1032, ["boards", "active", "summary", "tab", "tabs", "panel", "has-more", "paging", "page-error", "issue-open", "compact", "refreshing", "onSelect", "onLoadMore", "onTab"]),
      ee("div", {
        ref_key: "body",
        ref: ce,
        class: "kanban-body"
      }, [
        ee("div", {
          ref_key: "main",
          ref: re,
          class: "kanban-main",
          inert: V.value || void 0
        }, [
          ee("div", {
            id: s(b),
            class: "kanban-content",
            role: "tabpanel",
            "aria-label": d.value?.tab ?? "Board"
          }, [
            F.value && !d.value?.issue ? (m(), T("div", ho, ye(F.value), 1)) : H("", !0),
            s(h) ? (m(), T("div", go, [
              K(s(Oe), {
                icon: "tabler:alert-circle",
                "aria-hidden": "true"
              }),
              ee("span", null, ye(s(lt)(s(h)).message), 1),
              K(s(Be), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: x[2] || (x[2] = (j) => s(O) ? R() : s(J).refresh(!0))
              })
            ])) : H("", !0),
            d.value ? s(y) ? (m(), T("div", ko, "This board is no longer available in Kanban.")) : !ae.value && s(r) ? (m(), T("div", wo, [
              K(Mn, {
                variant: d.value.tab === "board" ? "board" : "rows",
                label: "Loading boards…",
                compact: Y.value
              }, null, 8, ["variant", "compact"])
            ])) : s(E) && !s(M) && !s(h) ? (m(), T("div", xo, [
              x[8] || (x[8] = nt(" Work has not finished setting up this board. ", -1)),
              K(s(Be), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: x[3] || (x[3] = (j) => s(J).refresh(!0))
              })
            ])) : !s(E) && !s(h) ? (m(), G(qt, {
              key: 6,
              role: "status",
              icon: "tabler:layout-kanban",
              title: "No Kanban boards are available.",
              cta: "New board",
              "cta-icon": "tabler:plus",
              onCta: ge
            })) : ae.value && d.value && s(E) && s(M) ? (m(), T(Ie, { key: 7 }, [
              (m(), G(_t, { max: 3 }, [
                (m(), G(s(Di), {
                  ref_key: "views",
                  ref: we,
                  key: s(E).board_id,
                  board: s(E),
                  schema: s(M),
                  route: d.value,
                  work: s(_),
                  "first-view": s(W),
                  "read-view": s(Q),
                  sequence: de.value,
                  "field-control": s(a),
                  "use-principal-names": s(ba),
                  invalidate: I,
                  compact: Y.value,
                  "filter-host": Ae.value,
                  "open-issue-state": Le.value,
                  onOpenIssue: _e,
                  onMoveForm: le,
                  onPrefetchIssue: P,
                  onCancelPrefetch: S
                }, null, 8, ["board", "schema", "route", "work", "first-view", "read-view", "sequence", "field-control", "use-principal-names", "compact", "filter-host", "open-issue-state"]))
              ], 1024)),
              ie.value ? (m(), T("div", So, " This view is not enabled for this board. ")) : (m(), G(_t, {
                key: s(E).board_id,
                max: 2
              }, [
                Ge.value ? (m(), G(ka, {
                  key: Ge.value.id,
                  placement: Ge.value,
                  board: s(E),
                  sequence: de.value,
                  onOpen: $e,
                  onChanged: I
                }, null, 8, ["placement", "board", "sequence"])) : d.value.tab === "search" ? (m(), G(s(c), {
                  ref_key: "search",
                  ref: Ee,
                  key: "search",
                  board: s(E),
                  schema: s(M),
                  work: s(_),
                  sequence: de.value,
                  onOpen: $e,
                  onDenied: A
                }, null, 8, ["board", "schema", "work", "sequence"])) : H("", !0)
              ], 1024))
            ], 64)) : H("", !0) : (m(), T("div", yo, "This Kanban link is not valid."))
          ], 8, po)
        ], 8, mo),
        d.value?.issue ? (m(), T("div", Mo, ye(F.value), 1)) : H("", !0),
        ae.value && d.value && s(E) && s(M) ? (m(), T(Ie, { key: 1 }, [
          fe.value ? (m(), G(s(o), {
            ref_key: "drawer",
            ref: Pe,
            key: fe.value,
            board: s(E),
            schema: s(M),
            work: s(_),
            surface: ce.value,
            "initial-issue": be,
            issue: d.value.issue,
            "summary-item": Ve.value?.item,
            "summary-assignee": Ve.value?.assignee,
            sequence: de.value,
            "planned-move": Ce.value,
            "full-page": V.value,
            "copy-status": F.value,
            onClose: s(J).closeIssue,
            onOpen: $e,
            onChanged: I,
            onDenied: A,
            onCopy: x[4] || (x[4] = (j) => Re("issue")),
            onMoveFinished: x[5] || (x[5] = (j) => xe.value = void 0),
            onFullPage: x[6] || (x[6] = (j) => V.value = j)
          }, {
            extensions: qe(({ issue: j }) => [
              K(s(Ui), {
                board: s(E).board_id,
                item: oe(j),
                placements: We.value
              }, null, 8, ["board", "item", "placements"])
            ]),
            _: 1
          }, 8, ["board", "schema", "work", "surface", "issue", "summary-item", "summary-assignee", "sequence", "planned-move", "full-page", "copy-status", "onClose"])) : H("", !0)
        ], 64)) : H("", !0)
      ], 512),
      K(Zi),
      B.value ? (m(), G(s(i), {
        key: 0,
        visible: Z.value,
        "onUpdate:visible": x[7] || (x[7] = (j) => Z.value = j),
        work: s(_),
        onCreated: s(J).created
      }, null, 8, ["visible", "work", "onCreated"])) : H("", !0)
    ], 8, bo));
  }
}), Co = { rootComponent: $o, plugins: [Vn] }, ts = /* @__PURE__ */ Object.freeze(/* @__PURE__ */ Object.defineProperty({
  __proto__: null,
  config: Co
}, Symbol.toStringTag, { value: "Module" }));
export {
  st as A,
  Go as B,
  Ko as C,
  zt as D,
  Zo as E,
  oa as F,
  zo as G,
  lt as H,
  Ya as I,
  qt as J,
  Xo as K,
  ha as L,
  Aa as M,
  ts as N,
  Ue as W,
  eo as _,
  Yo as a,
  es as b,
  Wo as c,
  va as d,
  ba as e,
  ca as f,
  Ha as g,
  cn as h,
  Vo as i,
  rt as j,
  ln as k,
  Bt as l,
  Rt as m,
  Ho as n,
  Jo as o,
  Pt as p,
  Qo as q,
  jo as r,
  Do as s,
  ua as t,
  No as u,
  Uo as v,
  Za as w,
  Mn as x,
  $n as y,
  pa as z
};
