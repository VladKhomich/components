import { u as fn, a as zn, b as Nn, P as Vn } from "./wc-runtime-CwXakTlw.js";
import { defineComponent as Fe, openBlock as m, createElementBlock as T, createElementVNode as Q, createVNode as H, unref as r, toDisplayString as he, renderSlot as It, createTextVNode as Qe, createCommentVNode as U, createBlock as X, createSlots as vn, withCtx as Re, normalizeClass as Ye, shallowRef as ue, ref as z, onScopeDispose as tt, shallowReactive as jn, watch as re, inject as Wn, provide as Dn, resolveDynamicComponent as bn, Fragment as $e, renderList as Ne, computed as Y, onErrorCaptured as Un, mergeProps as mn, h as jt, nextTick as Ue, useId as Lt, onMounted as Hn, Teleport as Et, normalizeStyle as lt, isMemoSame as Kn, withDirectives as ft, vShow as ht, withModifiers as dt, defineAsyncComponent as it, onDeactivated as Jn, onActivated as Gn, KeepAlive as _t } from "vue";
import { api as pn, on as Wt, loadByTagName as hn } from "@wippy-fe/proxy";
import { Icon as Le } from "@iconify/vue";
import Oe from "primevue/button";
import kt from "primevue/select";
import at from "primevue/skeleton";
import Yn from "primevue/menu";
import Xn from "primevue/popover";
import Zn from "primevue/tab";
import Qn from "primevue/tablist";
import ea from "primevue/tabs";
const ta = { class: "kx-empty" }, na = { class: "kx-empty-ico" }, aa = { class: "kx-empty-title" }, ia = {
  key: 0,
  class: "kx-empty-sub"
}, Tt = /* @__PURE__ */ Fe({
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
      Q("div", na, [
        H(r(Le), {
          icon: e.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      Q("div", aa, he(e.title), 1),
      e.hint || t.$slots.hint ? (m(), T("p", ia, [
        It(t.$slots, "hint", {}, () => [
          Qe(he(e.hint), 1)
        ])
      ])) : U("", !0),
      e.cta ? (m(), X(r(Oe), {
        key: 1,
        label: e.cta,
        onClick: a[0] || (a[0] = (n) => t.$emit("cta"))
      }, vn({ _: 2 }, [
        e.ctaIcon ? {
          name: "icon",
          fn: Re(({ class: n }) => [
            H(r(Le), {
              icon: e.ctaIcon,
              class: Ye(n),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : U("", !0)
    ]));
  }
}), ut = "/api/v1/work", oa = "kickside.work.kanban:pack", sa = "kickside.work.kanban:board_app";
class We extends Error {
  constructor(t, a, n) {
    super(n ?? (a === 403 ? "You do not have access to do that." : a === 404 ? "That board or issue is no longer available." : a ? "Work could not complete the request. Try again." : "Could not reach Work. Check your connection and try again.")), this.status = a, this.name = "WorkError", this.code = t?.code ?? t?.details?.code ?? t?.kind, this.retryable = t?.retryable ?? t?.details?.retryable ?? (a === void 0 || a >= 500);
  }
  code;
  retryable;
}
function st(e) {
  return e instanceof We && [401, 403, 404].includes(e.status ?? 0);
}
function Fo(e, t, a, n) {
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
function ra(e) {
  async function t(n, o, i) {
    let c;
    try {
      c = await e(i === void 0 ? { method: n, url: o } : { method: n, url: o, data: i });
    } catch (b) {
      const v = b?.response;
      throw new We(v?.data, v?.status);
    }
    const u = c.data;
    if (u?.success !== !0 || u.data === void 0) throw new We(u, 200);
    return u.data;
  }
  function a(n, o, i = {}) {
    return t("post", `${ut}/boards/${encodeURIComponent(n)}/${o}`, i);
  }
  return {
    boards(n) {
      const o = `ui_app=${encodeURIComponent(sa)}&include_counts=false&limit=50`, i = n === void 0 ? "" : "&after=" + encodeURIComponent(n);
      return t("get", `${ut}/boards?${o}${i}`);
    },
    packs: () => t("get", `${ut}/packs`),
    async createBoard(n) {
      const o = await t("post", `${ut}/boards`, n);
      if (!o.operation_id) return o;
      const i = Date.now() + 3e4;
      do {
        const c = await a(
          o.board_id,
          "move_status",
          { operation_id: o.operation_id }
        );
        if (c.status === "done") return o;
        if (c.status === "failed" || c.status === "cancelled")
          throw new We({ code: c.error_code }, 422, "Pack installation did not complete.");
        await new Promise((u) => setTimeout(u, 500));
      } while (Date.now() < i);
      throw new We({ retryable: !0 }, void 0, "The pack is still installing. Retry to check its progress.");
    },
    schema: (n) => a(n, "get_schema", { include_extensions: !0 }),
    boardRead: a,
    runView: (n, o) => t("post", `${ut}/views/${encodeURIComponent(n)}/run`, o)
  };
}
const Dt = {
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
function rt(e) {
  const t = e instanceof We ? e.code : void 0, a = t && /^[a-zA-Z0-9_]+$/.test(t) ? t : void 0;
  return {
    message: (a && Object.hasOwn(Dt, a) ? Dt[a] : void 0) || e instanceof Error && e.message || "Could not complete this action. Try again.",
    code: a
  };
}
function Ft() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
function ot(e) {
  if (Array.isArray(e)) return e;
  if (e === void 0 || Object.keys(e).length === 0) return [];
  throw new Error("Work returned an invalid collection.");
}
function zo(e, t, a) {
  const n = ue([]), o = ue(), i = ue(), c = z(!1), u = z(!1), b = z(!1), v = Ft();
  let s = !1;
  function S() {
    v(), n.value = [], o.value = void 0, i.value = void 0, c.value = !1, u.value = !1, b.value = !1;
  }
  async function B(L = !1) {
    const ee = L ? o.value : void 0;
    if (L && (b.value || ee === void 0)) return;
    const q = v();
    s = L, b.value = !0, i.value = void 0;
    try {
      const $ = await e(ee);
      if (!q()) return;
      const g = new Map((L ? n.value : []).map((N) => [t(N), N]));
      for (const N of ot($.rows)) g.set(t(N), N);
      n.value = Array.from(g.values()), o.value = $.after, u.value = $.incomplete === !0, c.value = !0;
    } catch ($) {
      if (!q()) return;
      st($) && (n.value = [], o.value = void 0, c.value = !1, u.value = !1, a?.($)), i.value = $;
    } finally {
      q() && (b.value = !1);
    }
  }
  return tt(S), { rows: n, after: o, error: i, pending: b, loaded: c, incomplete: u, reset: S, load: B, retry: () => B(s) };
}
const No = 20, Vo = ["description", "acceptance_criteria"], gn = ["title", "name", "description", "assignee", "priority", "story_points", "due_date"];
function jo(e) {
  return e.compiled;
}
function la(e) {
  const t = e.values.title ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function Wo(e, t) {
  const a = e.processes.find((o) => o.id === e.item_types.find((i) => i.id === t.type)?.process), n = (o) => a?.states.find((i) => i.id === o)?.name ?? o.replaceAll("_", " ");
  return typeof t.state == "string" ? n(t.state) : Object.values(t.state).map(n).join(", ");
}
function ua(e, t, a = []) {
  const n = new Map(e.fields.map((i) => [i.code, i])), o = /* @__PURE__ */ new Set([...a, ...gn, ...t?.fields ?? []]);
  return Array.from(o).flatMap((i) => {
    const c = n.get(i);
    return c && t?.fields.includes(i) ? [c] : [];
  });
}
function Do(e, t) {
  const a = e.item_types.find((i) => i.id === t.type), o = e.processes.find((i) => i.id === a?.process)?.states.find((i) => i.id === t.state)?.require;
  return ua(e, a, o).filter((i) => Object.hasOwn(t.value_states, i.code));
}
function Uo(e) {
  return gn.includes(e.code);
}
function Pt(e) {
  return e != null && e !== "" && (!Array.isArray(e) || e.length > 0);
}
function Ho(e, t, a, n) {
  const o = t.access.write && ot(t.transitions).find((v) => v.id === a && v.region === n);
  if (!o) return;
  const i = e.item_types.find((v) => v.id === t.item.type), u = e.processes.find((v) => v.id === i?.process)?.states.find((v) => v.id === o.to), b = new Set([...ot(o.require), ...u?.require ?? []].filter((v) => !Pt(t.item.values[v])));
  return e.fields.filter((v) => b.has(v.code) && t.field_edit?.[v.code] !== "field_denied" && (t.field_edit?.[v.code] === "editable" || v.transition_only));
}
function ca(e, t) {
  if (t === "gate" && e.id !== "reject") return "Finish the required review before moving this issue.";
  if (t === "parallel") return "Complete the required workflow branches before moving this issue.";
  const a = e.when;
  if (a?.rel === "blocks" && a.dir === "inward" && a.where?.field === "category" && a.where.op === "nin" && a.where.value?.length === 2 && a.where.value.includes("completed") && a.where.value.includes("canceled")) {
    if (a.q === "some") return "Link an open blocker to use this transition.";
    if (a.q === "none") return "Resolve or remove open blockers before using this transition.";
  }
  return "The current workflow rules or destination capacity block this transition.";
}
function Ko(e, t) {
  if (!t.access.write) return [];
  const { type: a, state: n } = t.item, o = e.processes.find((s) => s.id === e.item_types.find((S) => S.id === a)?.process), i = ot(o?.transitions), c = ot(t.transitions).filter((s) => !i.some((S) => S.id === s.id && S.preparer)), u = c.map((s) => ({ edge: s }));
  if (!o) return u;
  const b = new Set(o.states.flatMap(({ run: s }) => [s?.on_pass, s?.on_fail, s?.on_cancel, s?.on_exhausted])), v = typeof n == "string" ? [[void 0, n]] : Object.entries(n);
  for (const [s, S] of v) {
    const B = o.states.find((L) => L.id === S)?.kind;
    for (const L of i)
      L.preparer || L.people === !1 || L.people !== !0 && (L.auto || b.has(L.id)) || !L.any && !ot(L.from).includes(S) || c.some((q) => q.id === L.id && q.region === s) || u.push({ edge: { ...L, region: s }, reason: ca(L, B) });
  }
  return u;
}
function Jo(e, t, a) {
  const n = {}, o = [];
  for (const i of a) {
    const c = t[i];
    JSON.stringify(c) !== JSON.stringify(e[i]) && (Pt(c) ? n[i] = c : Pt(e[i]) && o.push(i));
  }
  return { ...Object.keys(n).length ? { values: n } : {}, ...o.length ? { clear: o } : {} };
}
class yn extends We {
  constructor(t, a) {
    super({ code: t?.code ?? a, retryable: !1 }, 200), this.finding = t;
  }
}
function da(e) {
  const t = e.outcomes.find((a) => a.rolled_back || !["applied", "unchanged"].includes(a.status));
  if (t || !e.applied && !e.outcomes.length) {
    const a = e.outcomes.find((n) => n.findings?.length && !n.rolled_back) ?? t;
    throw new yn(a?.findings?.[0], a?.status);
  }
  return e;
}
const Ut = {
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
function Go(e, t) {
  const a = rt(e), n = a.code, o = e instanceof yn && t?.fields.find((c) => c.code === e.finding?.field), i = n && Object.hasOwn(Ut, n) ? Ut[n] : a.message;
  return { code: n, message: o ? `${o.title}. ${i}` : i };
}
class Yo {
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
      throw n instanceof We && n.retryable || (this.pending = void 0), n;
    }
  }
}
function fa(e) {
  if (e && typeof e == "object" && "kind" in e && "id" in e) return e;
}
function Ht(e) {
  const t = typeof e == "string" ? { kind: "user", id: e } : fa(e);
  if (t?.id && (t.kind === "user" || t.kind === "group")) return { type: t.kind, id: t.id };
}
function va(e) {
  const t = jn(/* @__PURE__ */ new Map()), a = (o) => o.type + ":" + o.id, n = /* @__PURE__ */ new Set();
  return re(e, async (o) => {
    const i = /* @__PURE__ */ new Map();
    for (const u of o.flatMap((b) => Array.isArray(b) ? b : [b])) {
      const b = Ht(u);
      b && !t.has(a(b)) && !n.has(a(b)) && i.set(a(b), b);
    }
    const c = Array.from(i.keys());
    for (const u of c) n.add(u);
    for (let u = 0; u < c.length; u += 50) {
      const b = c.slice(u, u + 50);
      try {
        const { data: v } = await pn.post("/api/v1/principals/resolve", { refs: b.map((s) => i.get(s)) });
        if (!v?.success || !Array.isArray(v.principals)) continue;
        for (const s of v.principals)
          b.includes(a(s)) && s.label && s.label !== s.id && t.set(a(s), s.label);
      } catch {
      } finally {
        for (const v of b) n.delete(v);
      }
    }
  }, { immediate: !0 }), (o) => {
    const i = Ht(o);
    return i ? t.get(a(i)) : void 0;
  };
}
const kn = Symbol("kanban-markdown");
function ba(e) {
  Dn(kn, e);
}
function Xo() {
  const e = Wn(kn);
  if (!e) throw new Error("Markdown content renders inside the Kanban page.");
  return e;
}
function ma(e, t, a, n = !1, o) {
  return e.boardRead(t, "get", {
    item: { id: a },
    ...n ? { include: ["transitions"] } : {},
    ...o === void 0 ? {} : { min_seq: o }
  });
}
async function Zo(e, t, a) {
  return pa(await e.boardRead(t, "query", a));
}
function pa(e) {
  if (e.reindexing || e.incomplete) throw new We({ code: "work_read_incomplete" }, 503);
  return { rows: e.items, after: e.after, incomplete: e.incomplete };
}
function Qo(e, t, a) {
  return e.boardRead(t, "apply", { ...a, mode: "atomic" }).then(da);
}
function wn(e) {
  let t, a = !1, n = !1, o = !1, i = !1, c = -1 / 0, u;
  function b() {
    i || o || !n || u !== void 0 || (u = setTimeout(async () => {
      u = void 0, n = !1, o = !0, c = Date.now();
      const S = { minSeq: t, revalidate: a };
      a = !1;
      try {
        await e(S);
      } finally {
        o = !1, b();
      }
    }, Math.max(0, 1e3 - (Date.now() - c))));
  }
  function v(S, B = !1) {
    S !== void 0 && (!Number.isSafeInteger(S) || S < 0) || !B && S !== void 0 && t !== void 0 && S <= t || (a ||= B, S !== void 0 && (t = Math.max(t ?? 0, S)), n = !0, b());
  }
  function s() {
    i = !0, clearTimeout(u);
  }
  return { invalidate: v, stop: s };
}
function xn(e, t) {
  const a = () => t.invalidate(void 0, !0), n = Wt("component." + e, a), o = Wt("@reconnect", a);
  return () => {
    n(), o();
  };
}
const ha = {
  key: 1,
  class: "kanban-plugin-state",
  role: "status"
}, ga = {
  key: 2,
  class: "kanban-plugin-state",
  role: "status"
}, ya = /* @__PURE__ */ Fe({
  __name: "BoardPanel",
  props: {
    placement: {},
    board: {},
    sequence: {}
  },
  emits: ["open", "changed"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = z(), i = z(!1), c = z(!1);
    re(() => a.placement.tag, async (v, s, S) => {
      let B = !0;
      if (S(() => {
        B = !1;
      }), o.value = void 0, c.value = !1, i.value = !!v, !!v)
        try {
          await hn(v), B && (o.value = v);
        } catch {
          B && (c.value = !0);
        } finally {
          B && (i.value = !1);
        }
    }, { immediate: !0 });
    function u(v) {
      typeof v.detail?.itemId == "string" && v.detail.itemId && n("open", v.detail.itemId);
    }
    function b(v) {
      const s = v.detail?.seq;
      n("changed", typeof s == "number" && Number.isSafeInteger(s) && s >= 0 ? s : void 0);
    }
    return (v, s) => o.value && !c.value ? (m(), X(bn(o.value), {
      key: 0,
      class: "kanban-board-panel",
      "^board-id": e.board.board_id,
      "^can-write": String(e.board.access.write),
      "^sequence": e.sequence,
      onIssueOpen: u,
      onBoardChanged: b,
      onError: s[0] || (s[0] = (S) => c.value = !0)
    }, null, 40, ["^board-id", "^can-write", "^sequence"])) : i.value ? (m(), T("p", ha, "Loading " + he(e.placement.title) + "…", 1)) : (m(), T("p", ga, he(e.placement.title) + " is temporarily unavailable.", 1));
  }
}), ka = ["data-variant"], wa = { class: "kanban-visually-hidden" }, xa = {
  key: 0,
  class: "kanban-skeleton-board",
  "aria-hidden": "true"
}, Sa = { class: "kanban-column-head" }, Ma = { class: "kanban-skeleton-cards" }, $a = {
  key: 1,
  class: "kanban-skeleton-issue",
  "aria-hidden": "true"
}, Ca = {
  key: 2,
  class: "kanban-skeleton-rows",
  "aria-hidden": "true"
}, Sn = /* @__PURE__ */ Fe({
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
      Q("span", wa, he(e.label), 1),
      e.variant === "board" ? (m(), T("div", xa, [
        (m(), T($e, null, Ne(5, (n) => Q("div", {
          key: n,
          class: "kanban-skeleton-lane"
        }, [
          Q("div", Sa, [
            H(r(at), {
              animation: "none",
              width: "34%",
              height: "12px"
            })
          ]),
          Q("div", Ma, [
            (m(), T($e, null, Ne(4, (o) => H(r(at), {
              key: o,
              class: "kanban-skeleton-card",
              animation: "none",
              height: e.compact ? "60px" : "80px"
            }, null, 8, ["height"])), 64))
          ])
        ])), 64))
      ])) : e.variant === "issue" ? (m(), T("div", $a, [
        H(r(at), {
          animation: "none",
          width: "88%",
          height: "48px"
        }),
        (m(), T($e, null, Ne(6, (n) => H(r(at), {
          key: n,
          animation: "none",
          width: "65%",
          height: "28px"
        })), 64)),
        H(r(at), {
          animation: "none",
          width: "100%",
          height: "58px"
        })
      ])) : (m(), T("div", Ca, [
        (m(!0), T($e, null, Ne(e.rows, (n) => (m(), X(r(at), {
          key: n,
          animation: "none",
          height: "28px"
        }))), 128))
      ]))
    ], 8, ka));
  }
});
function wt(e) {
  return Array.isArray(e) ? e : [];
}
function Ia(e) {
  const a = (e?.view.where && "and" in e.view.where ? e.view.where.and : [e?.view.where]).find((n) => n && "field" in n && n.field === "type");
  if (a && "value" in a) {
    if (a.op === "in" && Array.isArray(a.value)) return new Set(a.value);
    if (a.op === "eq") return /* @__PURE__ */ new Set([a.value]);
  }
}
function Kt(e, t) {
  const a = Ia(t), n = wt(e.compiled.item_types).filter((s) => a ? a.has(s.id) : !s.plugin), o = new Set(n.map((s) => s.process)), i = wt(e.compiled.processes), c = /* @__PURE__ */ new Set(), u = i.filter((s) => o.has(s.id)).flatMap((s) => s.states).filter((s) => !c.has(s.id) && !!c.add(s.id)), b = wt(e.compiled.fields), v = b.find((s) => s.code === "priority");
  return {
    itemTypes: n,
    statuses: u,
    fields: b,
    definitions: i,
    typeLabels: Object.fromEntries(n.map((s) => [s.id, s.title])),
    statusLabels: Object.fromEntries(u.map((s) => [s.id, s.name || s.id])),
    priorityLabels: Object.fromEntries((v?.options ?? []).map((s) => [s.id, s.label ?? s.id]))
  };
}
function _a(e) {
  return ["key", "number"].includes(e.index) && e.access?.read === void 0;
}
function Mn(e) {
  return e?.id === "blocked" ? "danger" : e?.category === "completed" || e?.category === "done" || e?.id === "done" ? "success" : e?.category === "started" ? "info" : "secondary";
}
function qt(e) {
  if (!e || typeof e != "object" || Array.isArray(e)) return;
  const { kind: t, id: a } = e;
  if ((t === "user" || t === "group") && typeof a == "string") return { kind: t, id: a };
}
const xt = /* @__PURE__ */ new Map();
function Ta(e) {
  let t = xt.get(e);
  return t || (t = hn(e).catch((a) => {
    throw xt.delete(e), a;
  }), xt.set(e, t)), t;
}
const gt = /* @__PURE__ */ Fe({
  __name: "ExtensionElement",
  props: {
    placement: {},
    input: {}
  },
  emits: ["filter"],
  setup(e, { emit: t }) {
    const a = e, n = t, o = z(), i = z(!1), c = Y(() => Object.fromEntries(Object.entries(a.input).map(([u, b]) => [
      "^" + u,
      b != null && typeof b == "object" ? JSON.stringify(b) : b
    ])));
    return re(() => a.placement.tag, async (u, b, v) => {
      let s = !0;
      if (v(() => {
        s = !1;
      }), o.value = void 0, i.value = !1, !!u)
        try {
          await Ta(u), s && (o.value = u);
        } catch {
          s && (i.value = !0);
        }
    }, { immediate: !0 }), Un(() => (i.value = !0, !1)), (u, b) => o.value && !i.value ? (m(), X(bn(o.value), mn({ key: 0 }, c.value, {
      onWorkFilter: b[0] || (b[0] = (v) => n("filter", v.detail))
    }), null, 16)) : U("", !0);
  }
}), Pa = [{ field: "rank" }], vt = 20, $n = 10, Cn = 25;
function zt(...e) {
  const t = e.flatMap((a) => a ? "and" in a ? a.and : [a] : []);
  return t.length > 1 ? { and: t } : t[0];
}
function Jt(e, t) {
  const { where: a, scopes: n, order: o } = e.view, i = zt(a, ...t.map((u) => u.where)), c = [...n ?? [], ...t.flatMap((u) => u.scope ? [u.scope] : [])];
  return {
    ...i ? { where: i } : {},
    ...c.length ? { scopes: c } : {},
    order: o ?? Pa
  };
}
function Gt(e, t, a, n) {
  return JSON.stringify([e, t, a.view_id, a.view, n]);
}
function Yt(e, t, a, n = vt) {
  return {
    ...e,
    where: zt(e.where, { field: "state", op: "eq", value: t.state }, t.lane),
    after: t.after,
    min_seq: a,
    limit: n
  };
}
function Rt(e, t) {
  const a = /* @__PURE__ */ new Map();
  let n, o = !1, i;
  async function c() {
    const u = await e.boardRead(t, "list_views", { limit: 50, after: n });
    for (const b of Array.isArray(u.views) ? u.views : []) {
      if (!("view" in b)) continue;
      const v = b.view?.type;
      (v === "kanban_board" || v === "kanban_backlog") && !a.has(v) && a.set(v, b);
    }
    n = u.after, o = !n;
  }
  return async (u) => {
    for (; !a.has(u) && !o; )
      i ??= c().finally(() => {
        i = void 0;
      }), await i;
    const b = a.get(u);
    if (b) {
      if (b.view.boards || u === "kanban_board" && b.view.group_by !== "state")
        throw new Error("This saved view no longer selects a single Kanban board.");
      return b;
    }
    throw new Error(u === "kanban_board" ? "This board needs a shared Board view." : "This board needs a shared Backlog view.");
  };
}
function In(e) {
  return e === "board" ? "kanban_board" : "kanban_backlog";
}
function qa(e, t, a) {
  if (!(t === "backlog" && a.view.group_by))
    return e.runView(a.view_id, { limit: t === "board" ? $n : Cn });
}
function pt(e) {
  if (e.reindexing) throw new Error("Work is indexing this view. Try again shortly.");
  if (e.incomplete || e.group_limited) throw new Error("Work could only read part of this view. Try narrowing the filters.");
  return e;
}
function Ra(e, t, a, n) {
  return e.boardRead(t, "get", { item: { id: a }, include: n });
}
function At(e) {
  return typeof e.values.title == "string" ? e.values.title : e.key;
}
const Aa = /^[a-z][a-z0-9._]*-[a-z0-9._-]*$/, _n = /^[a-zA-Z0-9_.-]+(?::[a-zA-Z0-9_.-]+)*$/, Ba = ["card_badge", "drawer_panel", "board_panel", "filter"], Oa = ["read", "write", "delete", "admin"], La = /* @__PURE__ */ new Set(["eq", "neq", "in", "nin", "lt", "lte", "gt", "gte", "has", "is_null", "starts_with", "contains"]);
function Xe(e) {
  return !!e && typeof e == "object" && !Array.isArray(e);
}
function Ke(e) {
  return typeof e == "string" && e.length <= 255 && !!e.trim() && !e.includes("\0");
}
function Ea(e) {
  return !Xe(e) || !Ke(e.id) || !_n.test(e.id) || !Ke(e.title) || !Ke(e.plugin) || !Ke(e.slot) || !Ba.includes(e.slot) || !Ke(e.access) || !Oa.includes(e.access) || !Number.isSafeInteger(e.order) || !Ke(e.target) || (e.slot !== "filter" || e.tag !== void 0) && (!Ke(e.tag) || !Aa.test(e.tag)) ? !1 : e.slot === "filter" ? /^(field|scope|operand):[\w.:-]+$/.test(e.target) : e.slot === "board_panel" ? /^board:[a-z][a-z0-9_-]*$/.test(e.target) : /^item(?::[\w.-]+)?$/.test(e.target);
}
function Nt(e, t) {
  if (!t.read || !Array.isArray(e)) return [];
  const a = e.filter(Ea).sort((i, c) => i.order - c.order || (i.id < c.id ? -1 : i.id === c.id ? 0 : 1)), n = /* @__PURE__ */ new Map(), o = /* @__PURE__ */ new Set();
  return a.filter((i) => {
    const c = i.slot === "board_panel" ? i.target : i.id, u = n.get(i.slot) ?? 0;
    return !t[i.access] || o.has(c) || u >= 16 ? !1 : (o.add(c), n.set(i.slot, u + 1), !0);
  });
}
function Tn(e, t) {
  const a = e.filter((n) => n.slot === "card_badge" && Pn(n, t));
  return { visible: a.slice(0, 2), overflow: a.slice(2) };
}
function Pn(e, t) {
  return e.target === "item" || e.target === "item:" + t;
}
function Fa(e, t) {
  return {
    panels: e.filter((a) => a.slot === "drawer_panel" && Pn(a, t)),
    badges: Tn(e, t).overflow
  };
}
function qn(e) {
  return { id: e.id, key: e.key, type: e.type, state: e.state, title: At(e) };
}
function bt(e, t = 0) {
  return e === null || typeof e == "boolean" || typeof e == "string" ? !0 : typeof e == "number" ? Number.isFinite(e) : t >= 3 ? !1 : Array.isArray(e) ? e.length <= 100 && e.every((a) => bt(a, t + 1)) : Xe(e) && Object.entries(e).length <= 16 && Object.entries(e).every(([a, n]) => /^[a-zA-Z][\w]*$/.test(a) && bt(n, t + 1));
}
function za(e, t) {
  if (e.slot !== "filter" || !Xe(t)) return;
  const a = e.target.indexOf(":"), n = e.target.slice(0, a), o = e.target.slice(a + 1);
  if (n === "scope")
    return t.id !== o || !Xe(t.where) || !bt(t.where) || Object.keys(t).length !== 2 || !Object.values(t.where).every(Xe) ? void 0 : { scope: { id: o, where: t.where } };
  if (!(Object.keys(t).length !== 3 || !Ke(t.field) || !_n.test(t.field) || !Ke(t.op) || !La.has(t.op))) {
    if (n === "field" && t.field === o && bt(t.value))
      return { where: { field: o, op: t.op, value: t.value } };
    if (n === "operand" && Xe(t.value) && Object.keys(t.value).length === 1) {
      const i = t.value.$operand;
      return !Xe(i) || i.id !== o || !bt(i) ? void 0 : { where: { field: t.field, op: t.op, value: { $operand: i } } };
    }
  }
}
const Rn = {
  epic: "tabler:bolt",
  story: "tabler:bookmark",
  task: "tabler:square-check",
  bug: "tabler:bug",
  sub_task: "tabler:subtask"
}, Bt = {
  highest: "tabler:chevrons-up",
  high: "tabler:chevron-up",
  medium: "tabler:equal",
  low: "tabler:chevron-down",
  lowest: "tabler:chevrons-down"
};
function Na(e) {
  return Rn[e] ?? "tabler:point";
}
const Xt = ["blue", "violet", "amber", "success", "info"];
function Zt(e) {
  let t = 0;
  for (const a of e) t = Math.imul(t, 31) + a.charCodeAt(0) | 0;
  return Xt[Math.abs(t) % Xt.length];
}
function Va(e) {
  return e?.trim().split(/\s+/).slice(0, 2).map((t) => Array.from(t)[0]).join("").toUpperCase();
}
const ja = [
  .../* @__PURE__ */ new Set([
    ...Object.values(Rn),
    ...Object.values(Bt),
    "tabler:point",
    "tabler:flag",
    "tabler:user",
    "tabler:grip-vertical"
  ])
];
function An(e) {
  return "kanban-glyph-" + e.replace(/[^a-z0-9]+/gi, "-");
}
const et = ({ name: e }) => jt(
  "svg",
  { class: "kanban-glyph", viewBox: "0 0 24 24", "aria-hidden": "true", focusable: "false" },
  [jt("use", { href: "#" + An(e) })]
);
et.props = ["name"];
const Wa = {
  key: 0,
  class: "kanban-person"
}, Da = ["title", "aria-label"], Ua = /* @__PURE__ */ Fe({
  __name: "IssueAssignee",
  props: {
    id: {},
    name: {},
    text: { type: Boolean }
  },
  setup(e) {
    const t = e, a = Y(() => t.name || "Assigned"), n = Y(() => Va(t.name));
    return (o, i) => e.text ? (m(), T("span", Wa, [
      Q("span", {
        class: Ye(["kanban-assignee", "kanban-tone-" + r(Zt)(e.id)]),
        "aria-hidden": "true"
      }, [
        n.value ? (m(), T($e, { key: 0 }, [
          Qe(he(n.value), 1)
        ], 64)) : (m(), X(r(et), {
          key: 1,
          name: "tabler:user"
        }))
      ], 2),
      Q("span", null, he(a.value), 1)
    ])) : (m(), T("span", {
      key: 1,
      class: Ye(["kanban-assignee", "kanban-tone-" + r(Zt)(e.id)]),
      title: a.value,
      role: "img",
      "aria-label": a.value
    }, [
      n.value ? (m(), T($e, { key: 0 }, [
        Qe(he(n.value), 1)
      ], 64)) : (m(), X(r(et), {
        key: 1,
        name: "tabler:user"
      }))
    ], 10, Da));
  }
}), Ha = {
  key: 0,
  class: "kanban-priority-label"
}, Ka = ["data-priority"], Ja = ["data-priority", "aria-label", "title"], Ga = /* @__PURE__ */ Fe({
  __name: "IssuePriority",
  props: {
    priority: {},
    label: {},
    text: { type: Boolean }
  },
  setup(e) {
    return (t, a) => e.text ? (m(), T("span", Ha, [
      Q("span", {
        class: "kanban-card-priority",
        "data-priority": e.priority,
        "aria-hidden": "true"
      }, [
        H(r(et), {
          name: r(Bt)[e.priority] ?? "tabler:flag"
        }, null, 8, ["name"])
      ], 8, Ka),
      Qe(" " + he(e.label ?? e.priority), 1)
    ])) : (m(), T("span", {
      key: 1,
      class: "kanban-card-priority",
      role: "img",
      "data-priority": e.priority,
      "aria-label": "Priority: " + (e.label ?? e.priority),
      title: "Priority: " + (e.label ?? e.priority)
    }, [
      H(r(et), {
        name: r(Bt)[e.priority] ?? "tabler:flag"
      }, null, 8, ["name"])
    ], 8, Ja));
  }
}), Ya = ["data-type", "aria-label", "title"], Xa = /* @__PURE__ */ Fe({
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
      H(r(et), {
        name: r(Na)(e.type)
      }, null, 8, ["name"])
    ], 8, Ya));
  }
}), Za = ["data-key", "data-card-id", "data-compact", "aria-busy"], Qa = ["tabindex", "aria-label", "title"], ei = { dir: "auto" }, ti = { class: "kanban-card-meta" }, ni = { class: "kanban-card-key" }, ai = {
  key: 1,
  class: "kanban-card-badges"
}, ii = ["title"], oi = ["title"], si = { key: 0 }, ri = ["title", "aria-label"], li = ["tabindex", "aria-label", "aria-describedby", "disabled"], Qt = /* @__PURE__ */ Fe({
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
    const a = e, n = t, o = Y(() => At(a.item)), i = Y(() => Tn(a.placements, a.item.type).visible), c = Y(() => typeof a.item.values.priority == "string" ? a.item.values.priority : void 0), u = Y(() => qt(a.item.values.assignee)), b = Y(() => {
      const v = a.item.values.labels;
      return Array.isArray(v) ? v.filter((s) => typeof s == "string") : [];
    });
    return (v, s) => (m(), T("article", {
      class: "kanban-card kx-card",
      "data-key": e.item.key,
      "data-card-id": e.item.id,
      "data-compact": e.compact || void 0,
      "aria-busy": e.pending || void 0,
      onPointerenter: s[6] || (s[6] = (S) => n("prefetch")),
      onPointerleave: s[7] || (s[7] = (S) => n("cancelPrefetch"))
    }, [
      Q("button", {
        type: "button",
        class: "kanban-card-title kx-focus-outline",
        tabindex: e.tabIndex,
        "aria-label": e.item.key + " " + o.value,
        title: o.value,
        onFocus: s[0] || (s[0] = (S) => {
          n("focus"), n("prefetch");
        }),
        onBlur: s[1] || (s[1] = (S) => n("cancelPrefetch")),
        onClick: s[2] || (s[2] = (S) => n("open"))
      }, [
        Q("span", ei, he(o.value), 1)
      ], 40, Qa),
      Q("div", ti, [
        H(Xa, {
          type: e.item.type,
          label: e.context.typeLabels[e.item.type]
        }, null, 8, ["type", "label"]),
        Q("span", ni, he(e.item.key), 1),
        c.value ? (m(), X(Ga, {
          key: 0,
          priority: c.value,
          label: e.context.priorityLabels[c.value]
        }, null, 8, ["priority", "label"])) : U("", !0),
        i.value.length || b.value.length || e.parent ? (m(), T("div", ai, [
          e.parent ? (m(), T("span", {
            key: 0,
            class: "kanban-card-chip kx-tag-sm kx-tone-violet",
            "data-parent": "",
            title: "Parent: " + e.parent.key + " " + r(At)(e.parent)
          }, [
            Q("span", null, he(e.parent.key), 1)
          ], 8, ii)) : b.value.length ? (m(), T("span", {
            key: 1,
            class: "kanban-card-chip kx-tag-sm kx-tone-neutral",
            title: "Labels: " + b.value.join(", ")
          }, [
            Q("span", null, he(b.value[0]), 1),
            b.value.length > 1 ? (m(), T("b", si, "+" + he(b.value.length - 1), 1)) : U("", !0)
          ], 8, oi)) : U("", !0),
          (m(!0), T($e, null, Ne(i.value, (S) => (m(), X(gt, {
            key: S.id,
            placement: S,
            input: { item: r(qn)(e.item) }
          }, null, 8, ["placement", "input"]))), 128))
        ])) : U("", !0),
        typeof e.item.values.story_points == "number" ? (m(), T("span", {
          key: 2,
          class: "kanban-points",
          title: e.item.values.story_points + " story points",
          "aria-label": e.item.values.story_points + " story points"
        }, he(e.item.values.story_points), 9, ri)) : U("", !0),
        u.value ? (m(), X(Ua, {
          key: 3,
          id: u.value.id,
          name: e.person
        }, null, 8, ["id", "name"])) : U("", !0)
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
        onPointerdown: s[3] || (s[3] = (S) => n("pointer", S)),
        onKeydown: s[4] || (s[4] = (S) => n("pickup", S)),
        onClick: s[5] || (s[5] = (S) => n("menu", S))
      }, [
        H(r(et), { name: "tabler:grip-vertical" })
      ], 40, li)) : U("", !0)
    ], 40, Za));
  }
}), Bn = 8, ui = 18;
function On(e, t, a, n, o, i) {
  const c = Math.max(0, Math.floor(e / a) - 1), u = Math.min(n, c + o, Math.ceil((e + t) / a) + 1);
  return Array.from({ length: Math.max(0, u - c) }, (v, s) => s + c);
}
function ci(e, t, a, n, o) {
  return On(e, t, a, n, Bn);
}
function di(e, t, a, n, o) {
  return On(e, t, a, n, ui);
}
function fi(e, t, a, n, o, i = "after") {
  if (e === o) return;
  const c = n.filter((S) => S !== e), u = o === void 0 ? -1 : c.indexOf(o);
  if (o !== void 0 && u < 0) return;
  const b = u < 0 ? c.length : u + (i === "after" ? 1 : 0), v = c[b], s = c[b - 1];
  if (!(t === a && (n.indexOf(e) === b || !v && !s)))
    return { item: e, source: t, target: a, ...s ? { after: s } : {}, ...v ? { before: v } : {} };
}
const Ge = (e, t, a) => Math.max(t, Math.min(a, e)), ct = ({ x: e, y: t }) => "translate3d(" + e + "px," + t + "px,0)", St = (e) => ({ x: e.clientX, y: e.clientY });
function en(e, t, a) {
  const n = Math.min(48, (a - t) / 3);
  return e < t + n ? -Math.round(18 * Ge((t + n - e) / n, 0, 1)) : e > a - n ? Math.round(18 * Ge((e - a + n) / n, 0, 1)) : 0;
}
function vi(e) {
  const t = ue(), a = z(), n = ue(), o = ue(), i = z(!1), c = z(""), u = z(!1);
  let b, v = 0, s, S, B, L, ee = !1;
  const q = (l) => e.columns().find((h) => h.id === l), $ = (l) => e.columns().findIndex((h) => h.id === l), g = (l) => e.columnElement($(l))?.querySelector(".kanban-column-body");
  function N(l) {
    B = l, a.value ? a.value.style.transform = ct(l) : o.value && (o.value = { ...o.value, transform: ct(l) });
  }
  function G(l) {
    B = { x: l.left, y: l.top }, o.value = { width: l.width + "px", height: l.height + "px", transform: ct(B) };
  }
  function J(l) {
    const h = t.value;
    !h || h.target.column === l.column && h.target.row === l.row || (t.value = { ...h, target: l }, h.target.column !== l.column && e.hold([.../* @__PURE__ */ new Set([h.source.column, l.column])]), c.value = q(l.column)?.title + ", position " + (l.row + 1) + ".");
  }
  function Ce(l, h, y, V) {
    t.value = { item: l, source: h, target: h, keyboard: V }, n.value = l, G(y), e.hold([h.column]), c.value = "Picked up " + l.key + ". " + q(h.column)?.title + ", position " + (h.row + 1) + ".", V && e.viewport.value?.focus({ preventScroll: !0 });
  }
  function ae(l, h, y) {
    if (l.button !== 0 || !l.isPrimary || b || t.value || u.value || !e.canMove(y.id)) return;
    const V = l.currentTarget.closest("[data-card-id]");
    if (!V) return;
    const I = St(l);
    b = {
      id: l.pointerId,
      source: h,
      item: y,
      rect: V.getBoundingClientRect(),
      start: I,
      point: I,
      overBoard: !0,
      rtl: getComputedStyle(V).direction === "rtl"
    };
  }
  function de(l) {
    const h = b;
    if (!(!h || l.pointerId !== h.id)) {
      if (h.point = St(l), !t.value) {
        if (Math.hypot(h.point.x - h.start.x, h.point.y - h.start.y) < 5) return;
        e.viewport.value?.setPointerCapture(h.id), Ce(h.item, h.source, h.rect, !1);
      }
      v || (v = requestAnimationFrame(ge));
    }
  }
  function Ae(l, h) {
    const y = e.viewport.value;
    if (!y) return;
    const { x: V, y: I } = l.point, K = y.getBoundingClientRect();
    if (l.overBoard = V >= K.left && V <= K.right && I >= K.top && I <= K.bottom, !l.overBoard) return;
    const ve = y.scrollLeft, ne = l.rtl ? K.right - V - ve : V - K.left + ve, ce = Ge(Math.floor(ne / e.columnStride()), 0, e.columns().length - 1), be = e.columns()[ce], oe = e.columnElement(ce)?.querySelector(".kanban-column-body");
    if (!be || !oe) return;
    const ze = oe.getBoundingClientRect(), _e = oe.scrollTop, w = e.rowStride(), x = be.items.length - +(be.id === h.source.column);
    let R = I - ze.top - e.rowGap() + _e;
    const W = h.target.column === be.id ? h.target.row : void 0;
    W !== void 0 && R >= W * w && (R = Math.max(W * w, R - w)), J({ column: be.id, row: Ge(Math.floor(R / w + 0.5), 0, x) });
    const fe = en(V, K.left, K.right), Me = en(I, ze.top, K.bottom), Be = fe ? y.scrollWidth - y.clientWidth : 0, Ve = fe ? Ge(ve + fe, l.rtl ? -Be : 0, l.rtl ? 0 : Be) : ve, je = Me ? Ge(_e + Me, 0, oe.scrollHeight - oe.clientHeight) : _e;
    return { viewport: y, scroll: oe, oldX: ve, oldY: _e, nextX: Ve, nextY: je };
  }
  function ge() {
    v = 0;
    const l = b, h = t.value;
    if (!l || !h) return;
    const y = Ae(l, h);
    if (Ee(l), !y) return;
    const { oldX: V, oldY: I, nextX: K, nextY: ve } = y;
    V !== K && (y.viewport.scrollLeft = K), I !== ve && (y.scroll.scrollTop = ve), (V !== K || I !== ve) && (v = requestAnimationFrame(ge));
  }
  function Ee(l) {
    N({
      x: l.rect.left + l.point.x - l.start.x,
      y: l.rect.top + l.point.y - l.start.y
    });
  }
  function xe() {
    b && e.viewport.value?.hasPointerCapture(b.id) && e.viewport.value.releasePointerCapture(b.id), b = void 0, cancelAnimationFrame(v), v = 0;
  }
  function Pe(l) {
    const h = b;
    if (!h || l.pointerId !== h.id) return;
    const y = t.value;
    y && l.type === "pointerup" && (h.point = St(l), Ae(h, y), Ee(h)), xe(), y && (l.type === "pointerup" && h.overBoard ? qe() : P());
  }
  function Ie(l) {
    const h = g(l.column);
    if (!h) return;
    const y = h.querySelector(".kanban-row-track")?.getBoundingClientRect();
    if (!y) return;
    const V = y.top + l.row * e.rowStride(), I = h.getBoundingClientRect(), K = e.viewport.value?.getBoundingClientRect();
    if (!(!K || V + e.rowStride() < I.top || V > I.bottom || y.right < K.left || y.left > K.right))
      return { x: y.left, y: V };
  }
  async function ye(l) {
    const h = a.value;
    if (!h || s?.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const y = l ? { transform: ct(l) } : { opacity: 0 };
    S?.cancel(), S = h.animate([{ transform: ct(B) }, y], {
      duration: 150,
      easing: "cubic-bezier(.2,.75,.25,1)",
      fill: "forwards"
    }), await S.finished.catch(() => {
    }), l && N(l), S?.cancel();
  }
  function ie(l, h, y) {
    const I = y.items.filter((K) => K.id !== l.item.id)[l.target.row];
    return fi(
      l.item.id,
      h.state,
      y.state,
      y.items.map((K) => K.id),
      I?.id,
      I ? "before" : "after"
    );
  }
  function F() {
    o.value = void 0, n.value = void 0, i.value = !1;
  }
  async function P(l = !0) {
    const h = t.value;
    if (!h || u.value) return;
    xe(), u.value = !0, t.value = void 0, e.hold([]), await Ue(), await ye(Ie(h.source)), F(), c.value = "Move cancelled.", u.value = !1;
    const y = q(h.source.column);
    l && h.keyboard && y && await e.focus(h.item.id, y.state);
  }
  function te() {
    const l = t.value;
    if (!L || !l) return;
    const h = q(l.source.column), y = q(l.target.column);
    (!h || !y || (L.sequence === void 0 ? h !== L.source && y !== L.target : (h.asOf ?? -1) >= L.sequence && (y.asOf ?? -1) >= L.sequence)) && (t.value = void 0, L = void 0, u.value = !1);
  }
  re(e.columns, te);
  async function qe() {
    const l = t.value;
    if (!l || u.value) return;
    const h = q(l.source.column), y = q(l.target.column), V = h && y && ie(l, h, y);
    if (!h || !y || !V || !e.canMove(l.item.id)) {
      await P();
      return;
    }
    u.value = !0;
    const I = Ie(l.target);
    t.value = { ...l, placed: !0 }, e.hold([]);
    const K = e.move(V);
    await Ue(), await ye(I), i.value = !0;
    const ve = await K;
    if (!ee) {
      if (ve.status === "applied") {
        F(), c.value = "Moved " + l.item.key + " to " + y.title + ".", L = { sequence: ve.sequence, source: h, target: y }, te(), l.keyboard && await e.focus(l.item.id, y.state);
        return;
      }
      i.value = !1, t.value = void 0, await Ue(), await ye(Ie(l.source)), F(), c.value = ve.status === "fields" ? "Complete the required fields to move " + l.item.key + "." : "Move refused. " + l.item.key + " returned to " + h.title + ".", u.value = !1, l.keyboard && ve.status !== "fields" && await e.focus(l.item.id, h.state);
    }
  }
  function C(l, h, y) {
    if (l.key !== " " || t.value || u.value || !e.canMove(y.id)) return;
    const V = l.currentTarget.closest("[data-card-id]");
    V && (l.preventDefault(), l.stopPropagation(), Ce(y, h, V.getBoundingClientRect(), !0));
  }
  async function j(l) {
    const h = t.value;
    if (!h?.keyboard || h.placed || u.value) return;
    const { key: y } = l;
    if (y === "Tab") {
      P(!1);
      return;
    }
    if (![" ", "Enter", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"].includes(y)) return;
    if (l.preventDefault(), y === " " || y === "Enter") {
      await qe();
      return;
    }
    const V = y === "ArrowLeft" || y === "ArrowRight", I = y === "ArrowLeft" || y === "ArrowUp" ? -1 : 1, K = e.viewport.value && getComputedStyle(e.viewport.value).direction === "rtl", ve = $(h.target.column), ne = e.columns()[Ge(ve + (V ? I * (K ? -1 : 1) : 0), 0, e.columns().length - 1)];
    if (!ne) return;
    const ce = Ge(h.target.row + (V ? 0 : I), 0, ne.items.length - +(ne.id === h.source.column));
    J({ column: ne.id, row: ce }), await e.reveal(ne.id, ce);
    const be = Ie({ column: ne.id, row: ce });
    be && t.value?.target.column === ne.id && t.value.target.row === ce && N(be);
  }
  function Z(l) {
    l.key !== "Escape" || !t.value || u.value || (l.preventDefault(), l.stopPropagation(), P());
  }
  function me() {
    t.value && !u.value ? P(!1) : b && xe();
  }
  return re([e.viewport, e.active], ([l, h], y, V) => {
    const I = l?.ownerDocument.defaultView;
    !h || !I || (s = I, I.addEventListener("pointermove", de, { passive: !0 }), I.addEventListener("pointerup", Pe), I.addEventListener("pointercancel", Pe), I.addEventListener("keydown", Z, !0), I.addEventListener("blur", me), V(() => {
      I.removeEventListener("pointermove", de), I.removeEventListener("pointerup", Pe), I.removeEventListener("pointercancel", Pe), I.removeEventListener("keydown", Z, !0), I.removeEventListener("blur", me), xe(), t.value && !u.value && P(!1);
    }));
  }, { flush: "post" }), tt(() => {
    ee = !0, xe(), S?.cancel(), e.hold([]);
  }), { pick: t, moving: u, lift: a, liftItem: n, liftBox: o, landing: i, announcement: c, begin: ae, pickup: C, keyboard: j, finish: qe, start: Ce, setTarget: J };
}
const bi = {
  key: 0,
  class: "kanban-window-tools"
}, mi = {
  key: 1,
  class: "kanban-status-nav",
  "aria-label": "Jump to status"
}, pi = ["data-moving", "data-compact"], hi = { class: "kanban-column-head" }, gi = ["data-status-tone"], yi = ["title"], ki = ["aria-label"], wi = ["onScrollPassive"], xi = ["onKeydown"], Si = {
  key: 1,
  class: "kanban-drop-slot",
  "aria-hidden": "true"
}, Mi = {
  key: 0,
  class: "kanban-column-footer"
}, $i = {
  key: 0,
  role: "alert"
}, Ci = {
  key: 1,
  class: "kanban-column-empty"
}, Ii = ["id"], _i = {
  class: "kanban-visually-hidden",
  role: "status"
}, tn = 2, Ti = /* @__PURE__ */ Fe({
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
    const n = e, o = a, i = z(), c = z(), u = ue([]), b = z(0), v = z(0), s = z(0), S = z(), B = ue(/* @__PURE__ */ new Map()), L = Lt(), ee = z(0), q = z(0), $ = Y(() => (n.compact ? 60 : 80) + q.value), g = Y(() => b.value <= 520), N = z(0);
    re(b, (d) => {
      (!n.frozen || !N.value) && (N.value = d);
    }, { immediate: !0 });
    const G = Y(() => Math.max(
      (g.value ? 260 : 216) + ee.value,
      (N.value + ee.value) / Math.min(5, n.columns.length || 1)
    )), J = Y(() => Math.max(b.value, G.value * n.columns.length - ee.value)), Ce = Y(() => {
      const d = n.openIssueState;
      if (!d) return -1;
      const p = typeof d == "string" ? [d] : Object.values(d);
      return n.columns.findIndex((f) => p.includes(f.state));
    });
    re([Ce, b, G], ([d]) => {
      d >= 0 && b.value && Me(d);
    }, { flush: "post" });
    const ae = vi({
      viewport: i,
      active: () => n.active,
      columns: () => n.columns,
      columnElement: fe,
      columnStride: () => G.value,
      rowStride: () => $.value,
      rowGap: () => q.value,
      canMove: be,
      hold: (d) => o("hold", d),
      move: (d) => n.move(d),
      reveal: Be,
      focus: (d, p) => Ve(d, p, !0)
    }), { pick: de, moving: Ae, lift: ge, liftItem: Ee, liftBox: xe, landing: Pe, announcement: Ie } = ae, ye = Y((d) => {
      if (!b.value || !v.value) return [];
      const p = ci(s.value, b.value, G.value, n.columns.length), f = de.value ? [de.value.source.column, de.value.target.column].map((_) => n.columns.findIndex((A) => A.id === _)) : [];
      for (const _ of new Set(f))
        if (!(_ < 0 || p.includes(_))) {
          if (p.length === Bn) {
            const A = p.find((O) => O * G.value < s.value - G.value && !f.includes(O)) ?? [...p].reverse().find((O) => !f.includes(O));
            A !== void 0 && p.splice(p.indexOf(A), 1);
          }
          p.push(_);
        }
      return f.length && p.sort((_, A) => _ - A), d?.length === p.length && p.every((_, A) => _ === d[A]) ? d : p;
    }), ie = ue([]);
    let F = 0;
    function P() {
      F = 0;
      const d = ye.value, p = ie.value.filter((O) => d.includes(O)), f = d.filter((O) => !p.includes(O)), _ = (O) => O * G.value < s.value + b.value && (O + 1) * G.value > s.value, A = [...f.filter(_), ...f.filter((O) => !_(O))].slice(0, tn);
      ie.value = [...p, ...A].sort((O, le) => O - le), f.length > A.length && (F = requestAnimationFrame(P));
    }
    re(ye, (d) => {
      cancelAnimationFrame(F), F = 0, d.filter((f) => !ie.value.includes(f)).length <= tn || !ie.value.length || de.value ? ie.value = d : P();
    }, { immediate: !0 });
    const te = Y(() => s.value === 0 ? n.columns[0]?.id : s.value >= J.value - b.value - 1 ? n.columns.at(-1)?.id : n.columns[Math.round(s.value / G.value)]?.id), qe = Y(() => n.columns.map((d) => ({ id: d.id, title: d.title + " (" + d.count + ")" }))), C = Y(() => new Map(n.columns.flatMap((d) => d.items.map((p) => [p.id, p]))));
    function j(d) {
      return d.parent ? C.value.get(d.parent) : void 0;
    }
    const Z = Y(() => Object.fromEntries(n.context.statuses.map((d) => [d.id, Mn(d)]))), me = Y(() => ie.value.find((d) => n.columns[d].items.length > 0));
    let l, h = 0, y = 0, V;
    const I = /* @__PURE__ */ new Map();
    re(() => ie.value.map((d) => n.columns[d].id).join("\0"), () => {
      o("visible", ie.value.map((d) => n.columns[d].id));
    }, { immediate: !0 }), re(() => n.columns, async (d, p) => {
      const f = new Map(B.value), _ = $.value;
      for (const A of ie.value) {
        const O = d[A], le = p.find((M) => M.id === O.id), se = fe(A)?.querySelector(".kanban-column-body");
        if (!le || !se || le === O || !se.scrollTop || de.value?.source.column === O.id || de.value?.target.column === O.id) continue;
        const pe = Math.floor(se.scrollTop / _), ke = le.items[pe], k = ke && O.items.findIndex((M) => M.id === ke.id);
        k !== void 0 && k >= 0 && pe !== k && f.set(O.id, se.scrollTop + (k - pe) * _);
      }
      [...f].every(([A, O]) => B.value.get(A) === O) || await K(f);
    }), re($, (d, p) => {
      const f = new Map([...B.value, ...I]);
      I.clear();
      for (const [_, A] of f) f.set(_, A * d / p);
      K(f);
    }), Hn(() => {
      const d = i.value;
      if (!d) return;
      const p = () => {
        const f = getComputedStyle(d);
        q.value = parseFloat(f.rowGap) || 0, ee.value = parseFloat(f.columnGap) || 0, b.value = d.clientWidth, v.value = d.clientHeight;
      };
      p(), l = new ResizeObserver(([f]) => {
        !f || f.contentRect.width <= 0 || p();
      }), l.observe(d);
    }), re(() => n.active, (d) => {
      d || (cancelAnimationFrame(y), y = 0, I.clear(), V = void 0, h++, c.value?.hide());
    }), tt(() => {
      l?.disconnect(), cancelAnimationFrame(y), cancelAnimationFrame(F), h++;
    });
    async function K(d) {
      B.value = d, await Ue();
      for (const p of ie.value) {
        const f = fe(p)?.querySelector(".kanban-column-body");
        f && (f.scrollTop = d.get(n.columns[p].id) ?? 0);
      }
    }
    const ve = Y((d) => {
      const p = ie.value.map(f);
      return d?.length === p.length && p.every((_, A) => _ === d[A]) ? d : p;
      function f(_) {
        const A = n.columns[_], O = de.value, le = O?.source.column === A.id, se = O?.target.column === A.id;
        let pe = -1;
        if (O && (le || se && O.placed)) {
          const De = O.source.row;
          pe = A.items[De]?.id === O.item.id ? De : A.items.findIndex((mt) => mt.id === O.item.id);
        }
        const ke = A.items.length - +(pe >= 0), k = O && se ? Math.min(O.target.row, ke) : -1, M = ke + +(k >= 0), E = di(B.value.get(A.id) ?? 0, Math.max(0, v.value - 40), $.value, M), D = le || se ? O : void 0, Se = O?.placed ? Number(se && pe < 0) - Number(le && !se && pe >= 0) : 0, we = A.count + Se, Te = d?.find((De) => De.index === _);
        if (Te?.column.items === A.items && Te.preview === D && E.length === Te.window.length && E[0] === Te.window[0] && Te.slots === M)
          return Te.column === A ? Te : { ...Te, column: A, count: we };
        const Fn = E.map((De) => {
          if (De === k) return { row: De, base: De, item: O?.placed ? O.item : void 0 };
          const mt = De - +(k >= 0 && De > k), Vt = mt + +(pe >= 0 && mt >= pe);
          return { row: De, base: Vt, item: A.items[Vt] };
        });
        return { column: A, index: _, rows: Fn, window: E, slots: M, count: we, target: se && !O?.placed, preview: D };
      }
    });
    function ne(d, p) {
      return S.value ? p.some(({ item: f }) => f?.id === S.value) ? S.value : "" : d === me.value ? "first" : "";
    }
    function ce(d, p, f) {
      return S.value === d.id || !S.value && p === me.value && f === 0 ? 0 : -1;
    }
    function be(d) {
      return n.writable && !n.pendingIds.has(d);
    }
    function oe() {
      return i.value && getComputedStyle(i.value).direction === "rtl";
    }
    function ze(d, p) {
      I.set(d, p.currentTarget.scrollTop), w();
    }
    function _e(d) {
      V = Math.abs(d.currentTarget.scrollLeft), w();
    }
    function w() {
      y || (y = requestAnimationFrame(() => {
        if (y = 0, V !== void 0 && (s.value = V, V = void 0), I.size) {
          B.value = new Map([...B.value, ...I]);
          for (const [d, p] of I) o("window", d, Math.floor(p / $.value));
          I.clear();
        }
      }));
    }
    const x = {
      mounted(d, { value: p }) {
        const f = B.value.get(p);
        f && (d.scrollTop = f);
      }
    };
    async function R(d) {
      const p = i.value;
      d < 0 || !p || (s.value = Math.min(d * G.value, p.scrollWidth - p.clientWidth), await Ue(), p.scrollLeft = oe() ? -s.value : s.value);
    }
    function W(d) {
      return R(n.columns.findIndex((p) => p.id === d));
    }
    function fe(d) {
      return i.value?.querySelector('[data-column-index="' + d + '"]');
    }
    function Me(d) {
      const p = d * G.value, f = Math.abs(i.value?.scrollLeft ?? 0);
      if (p < f || p + G.value - ee.value > f + b.value) return R(d);
    }
    async function Be(d, p) {
      const f = n.columns.findIndex((O) => O.id === d);
      await Me(f), await Ue();
      const _ = fe(f)?.querySelector(".kanban-column-body");
      if (!_ || p < 0) return;
      const A = p * $.value;
      A < _.scrollTop ? _.scrollTop = A : A + $.value > _.scrollTop + _.clientHeight && (_.scrollTop = A + $.value - _.clientHeight), B.value = new Map(B.value).set(d, _.scrollTop), await Ue();
    }
    async function Ve(d, p, f = !1) {
      const _ = de.value, A = _?.placed && _.item.id === d ? n.columns.find((ke) => ke.id === _.target.column) : n.columns.find((ke) => ke.items.some((k) => k.id === d)) ?? n.columns.find((ke) => ke.state === p);
      if (!A) {
        i.value?.focus();
        return;
      }
      const O = _?.placed && _.item.id === d ? _.target.row : A.items.findIndex((ke) => ke.id === d);
      await Be(A.id, O);
      const le = fe(n.columns.indexOf(A)), se = '[data-card-id="' + CSS.escape(d) + '"] ' + (f ? ".kanban-card-menu" : ".kanban-card-title"), pe = le?.querySelector(se);
      if (!pe) {
        le?.focus({ preventScroll: !0 });
        return;
      }
      S.value = d, pe.focus({ preventScroll: !0 });
    }
    t({ restore: Ve });
    function je(d, p, f) {
      if (!(d.target instanceof HTMLElement) || !d.target.classList.contains("kanban-card-title")) return;
      let _ = p, A = f;
      if (d.key === "ArrowDown") A++;
      else if (d.key === "ArrowUp") A--;
      else if (d.key === "ArrowRight") _ += oe() ? -1 : 1;
      else if (d.key === "ArrowLeft") _ += oe() ? 1 : -1;
      else return;
      const O = n.columns[_], le = O?.items[Math.min(A, O.items.length - 1)];
      !O || !le || (d.preventDefault(), Ve(le.id, O.state));
    }
    async function Je(d, p, f, _, A) {
      if (de.value || Ae.value || !be(f)) return;
      const O = n.columns.findIndex((E) => E.id === p), le = n.columns[O], se = n.columns.find((E) => E.id === _);
      if (!le || !se) return;
      const pe = le.items.findIndex((E) => E.id === f), ke = le.items[pe], k = fe(O)?.querySelector('[data-card-id="' + CSS.escape(f) + '"]');
      if (!k || !ke) return;
      const M = A ? Math.max(0, Math.min(pe + A, le.items.length - 1)) : se.items.length;
      ae.start(ke, { column: le.id, row: pe }, k.getBoundingClientRect(), d.detail === 0), ae.setTarget({ column: se.id, row: M }), await Be(se.id, M), await ae.finish();
    }
    async function nt(d, p, f, _) {
      const A = ++h, O = p.items.length, le = [
        { label: "Move up", disabled: _ === 0, command: () => Je(d, p.id, f.id, p.id, -1) },
        { label: "Move down", disabled: _ === O - 1, command: () => Je(d, p.id, f.id, p.id, 1) }
      ];
      u.value = [...le, { label: "Checking eligible statuses…", disabled: !0 }], c.value?.toggle(d);
      try {
        const se = await n.destinations(f);
        if (A !== h) return;
        u.value = [...le, ...se.map((pe) => ({
          label: n.context.statusLabels[pe] ?? pe,
          command: () => {
            const ke = n.columns.find((k) => k.state === pe);
            ke && Je(d, p.id, f.id, ke.id);
          }
        }))];
      } catch (se) {
        A === h && (u.value = [...le, { label: rt(se).message, disabled: !0 }]);
      }
    }
    function He(d) {
      const p = n.paging.get(d.id);
      return p === void 0 || p === !0 ? void 0 : rt(p).message;
    }
    return (d, p) => (m(), T($e, null, [
      (m(), X(Et, {
        to: e.statusHost,
        disabled: !e.statusHost,
        defer: !0
      }, [
        e.active && e.columns.length > 5 ? (m(), T("div", bi, [
          H(r(kt), {
            "model-value": te.value,
            options: qe.value,
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Jump to status",
            size: "small",
            "onUpdate:modelValue": W
          }, null, 8, ["model-value", "options"])
        ])) : e.active && g.value && e.columns.length > 1 ? (m(), T("nav", mi, [
          (m(!0), T($e, null, Ne(e.columns, (f) => (m(), X(r(Oe), {
            key: f.id,
            label: f.title,
            "aria-current": te.value === f.id ? "true" : void 0,
            size: "small",
            outlined: "",
            severity: "secondary",
            onClick: (_) => W(f.id)
          }, null, 8, ["label", "aria-current", "onClick"]))), 128))
        ])) : U("", !0)
      ], 8, ["to", "disabled"])),
      Q("section", {
        ref_key: "viewport",
        ref: i,
        class: "kanban-board-viewport kx-focus-outline",
        "data-moving": !!r(de) || r(Ae) || void 0,
        "data-compact": e.compact || void 0,
        "aria-label": "Workflow board",
        tabindex: "0",
        onScrollPassive: _e,
        onKeydown: p[3] || (p[3] = //@ts-ignore
        (...f) => r(ae).keyboard && r(ae).keyboard(...f))
      }, [
        Q("div", {
          class: "kanban-board-track",
          style: lt({ width: J.value + "px" })
        }, [
          (m(!0), T($e, null, Ne(ve.value, ({ column: f, index: _, rows: A, slots: O, count: le, target: se }, pe, ke, k) => {
            const M = [
              f,
              _,
              A,
              O,
              le,
              se,
              G.value,
              $.value,
              e.context,
              e.placements,
              e.compact,
              e.writable,
              e.pendingIds,
              e.paging,
              ne(_, A),
              ...A.map(({ item: D }) => D && e.person(D)),
              ...A.map(({ item: D }) => D && j(D))
            ];
            if (k && k.el && k.key === f.id && Kn(k, M)) return k;
            const E = (m(), T("section", {
              key: f.id,
              class: "kanban-column kx-focus-outline",
              style: lt({ width: G.value - ee.value + "px", insetInlineStart: _ * G.value + "px" }),
              "data-state": f.state,
              "data-column-index": _,
              "data-drop-target": se || void 0,
              "aria-label": f.title,
              tabindex: "-1"
            }, [
              Q("header", hi, [
                Q("span", {
                  class: "kanban-column-signal",
                  "data-status-tone": Z.value[f.state] ?? "secondary",
                  "aria-hidden": "true"
                }, null, 8, gi),
                Q("h2", {
                  title: f.title
                }, he(f.title), 9, yi),
                Q("span", {
                  class: "kanban-column-count",
                  "aria-label": le + " issues"
                }, he(le), 9, ki)
              ]),
              ft((m(), T("div", {
                class: "kanban-column-body",
                onScrollPassive: (D) => ze(f.id, D)
              }, [
                Q("div", {
                  class: "kanban-row-track",
                  style: lt({ height: O * $.value + "px" })
                }, [
                  (m(!0), T($e, null, Ne(A, ({ row: D, base: Se, item: we }) => (m(), T("div", {
                    key: we?.id ?? "drop-slot",
                    class: "kanban-row",
                    style: lt({
                      insetBlockStart: Se * $.value + "px",
                      height: $.value - q.value + "px",
                      transform: D === Se ? void 0 : "translateY(" + (D - Se) * $.value + "px)"
                    }),
                    onKeydown: (Te) => we && je(Te, _, D)
                  }, [
                    we ? (m(), X(Qt, {
                      key: 0,
                      item: we,
                      context: e.context,
                      placements: e.placements,
                      compact: e.compact,
                      writable: e.writable,
                      pending: e.pendingIds.has(we.id),
                      person: e.person(we),
                      parent: j(we),
                      "move-help": r(L),
                      "tab-index": ce(we, _, D),
                      onOpen: (Te) => o("open", we),
                      onFocus: (Te) => S.value = we.id,
                      onPrefetch: (Te) => o("prefetch", we.id),
                      onCancelPrefetch: p[0] || (p[0] = (Te) => o("cancelPrefetch")),
                      onMenu: (Te) => nt(Te, f, we, D),
                      onPickup: (Te) => r(ae).pickup(Te, { column: f.id, row: D }, we),
                      onPointer: (Te) => r(ae).begin(Te, { column: f.id, row: D }, we)
                    }, null, 8, ["item", "context", "placements", "compact", "writable", "pending", "person", "parent", "move-help", "tab-index", "onOpen", "onFocus", "onPrefetch", "onMenu", "onPickup", "onPointer"])) : (m(), T("div", Si))
                  ], 44, xi))), 128))
                ], 4),
                f.after ? (m(), T("div", Mi, [
                  He(f) ? (m(), T("p", $i, he(He(f)), 1)) : U("", !0),
                  H(r(Oe), {
                    label: He(f) ? "Retry" : "Load more issues",
                    text: "",
                    size: "small",
                    severity: "secondary",
                    loading: e.paging.get(f.id) === !0,
                    onClick: (D) => o("more", f)
                  }, null, 8, ["label", "loading", "onClick"])
                ])) : O ? U("", !0) : (m(), T("p", Ci, [
                  H(r(Le), {
                    icon: "tabler:inbox",
                    "aria-hidden": "true"
                  }),
                  p[4] || (p[4] = Qe(" No issues", -1))
                ]))
              ], 40, wi)), [
                [x, f.id]
              ])
            ], 12, ["data-state", "data-column-index", "data-drop-target", "aria-label"]));
            return E.memo = M, E;
          }, p, 1), 128))
        ], 4)
      ], 40, pi),
      r(xe) && r(Ee) ? ft((m(), T("div", {
        key: 0,
        ref_key: "lift",
        ref: ge,
        class: "kanban-drag-lift",
        style: lt(r(xe)),
        inert: "",
        "aria-hidden": "true"
      }, [
        H(Qt, {
          item: r(Ee),
          context: e.context,
          placements: [],
          compact: e.compact,
          writable: e.writable,
          pending: !1,
          person: e.person(r(Ee)),
          parent: j(r(Ee)),
          "tab-index": -1
        }, null, 8, ["item", "context", "compact", "writable", "person", "parent"])
      ], 4)), [
        [ht, !r(Pe)]
      ]) : U("", !0),
      Q("span", {
        id: r(L),
        class: "kanban-visually-hidden"
      }, "Press Space to pick up, use arrow keys to move, and press Space to drop or Escape to cancel.", 8, Ii),
      Q("span", _i, he(r(Ie)), 1),
      H(r(Yn), {
        ref_key: "menu",
        ref: c,
        model: u.value,
        popup: ""
      }, null, 8, ["model"])
    ], 64));
  }
});
function nn(e, t, a = []) {
  const { item: n, access: o, transitions: i, field_edit: c } = e;
  if (!o.write || n.id !== t.item || n.state !== t.source) return;
  const u = t.before || t.after ? [{
    op: "rank",
    item: n.id,
    ...t.before ? { before: t.before } : {},
    ...t.after ? { after: t.after } : {}
  }] : [];
  if (t.source === t.target)
    return u.length ? (u[0].expect_version = n.version, { operations: u, required: [] }) : void 0;
  const b = i?.find((s) => !s.region && s.to === t.target);
  if (!b) return;
  const v = [.../* @__PURE__ */ new Set([...b.require ?? [], ...a])].filter((s) => n.values[s] == null);
  if (!v.some((s) => c?.[s] !== "editable"))
    return {
      operations: [{ op: "transition", item: n.id, transition: b.id, expect_version: n.version }, ...u],
      required: v
    };
}
const Pi = { class: "kanban-filter-fields" }, qi = ["for"], Ri = {
  key: 0,
  class: "kanban-filter-chips",
  role: "group",
  "aria-label": "Active filters"
}, Ai = /* @__PURE__ */ Fe({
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
    const a = e, n = t, o = z(), i = z(), c = z(!1), u = Lt(), b = Y(() => {
      const q = a.context.fields.filter(_a), $ = [
        { id: "type", title: "Type", options: a.context.itemTypes.map((g) => ({ id: g.id, label: g.title })) },
        { id: "state", title: "Status", options: a.context.statuses.map((g) => ({ id: g.id, label: g.name })) },
        ...q.filter((g) => g.code === "priority" && g.options?.length).map((g) => ({ id: g.code, title: g.title ?? g.code, options: g.options ?? [] }))
      ];
      for (const g of a.placements) {
        if (g.slot !== "filter" || g.tag || !g.target.startsWith("field:")) continue;
        const N = g.target.slice(6);
        if ($.some((J) => J.id === N)) continue;
        const G = a.context.fields.find((J) => J.code === N)?.options;
        G?.length && $.push({ id: N, title: g.title, options: G });
      }
      return $;
    }), v = Y(() => a.placements.filter((q) => q.slot === "filter" && q.tag));
    function s(q, $) {
      const g = a.selection.filter((N) => N.id !== q);
      $ && g.push($), n("apply", g);
    }
    function S(q) {
      const $ = a.selection.find((g) => g.id === q)?.selection.where;
      return $ && "value" in $ ? $.value : void 0;
    }
    function B(q, $) {
      const g = q.options.find((N) => N.id === $);
      s(q.id, g ? {
        id: q.id,
        label: q.title + ": " + (g.label ?? g.id),
        selection: { where: { field: q.id, op: "eq", value: g.id } }
      } : void 0);
    }
    function L(q, $) {
      if ($ === null) return s(q.id);
      const g = za(q, $);
      g && s(q.id, { id: q.id, label: q.title, selection: g });
    }
    function ee() {
      c.value = !0, i.value?.querySelector('[role="combobox"]')?.focus({ preventScroll: !0 });
    }
    return (q, $) => (m(), T($e, null, [
      (m(), X(Et, {
        to: e.control,
        disabled: !e.control
      }, [
        Q("div", {
          ref_key: "anchor",
          ref: i,
          class: "kanban-filter-anchor"
        }, [
          H(r(Oe), {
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
            onClick: $[0] || ($[0] = dt((g) => o.value?.toggle(g), ["stop"]))
          }, {
            icon: Re(({ class: g }) => [
              H(r(Le), {
                icon: "tabler:filter",
                class: Ye(g),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["badge", "aria-label", "aria-expanded"]),
          H(r(Xn), {
            ref_key: "popover",
            ref: o,
            "append-to": "self",
            pt: { root: { class: "kanban-filter-popover" } },
            "aria-label": "Issue filters",
            onShow: ee,
            onHide: $[1] || ($[1] = (g) => c.value = !1)
          }, {
            default: Re(() => [
              Q("div", Pi, [
                (m(!0), T($e, null, Ne(b.value, (g) => (m(), T("div", {
                  key: g.id,
                  class: "kanban-filter-field"
                }, [
                  Q("label", {
                    for: r(u) + "-" + g.id
                  }, he(g.title), 9, qi),
                  H(r(kt), {
                    "input-id": r(u) + "-" + g.id,
                    "model-value": S(g.id),
                    options: g.options,
                    "option-label": "label",
                    "option-value": "id",
                    "aria-label": g.title,
                    placeholder: "Any",
                    size: "small",
                    fluid: "",
                    "show-clear": "",
                    "append-to": "self",
                    "onUpdate:modelValue": (N) => B(g, N)
                  }, null, 8, ["input-id", "model-value", "options", "aria-label", "onUpdate:modelValue"])
                ]))), 128)),
                (m(!0), T($e, null, Ne(v.value, (g) => (m(), X(gt, {
                  key: g.id,
                  placement: g,
                  input: { board: e.board, target: g.target, selection: e.selection.find((N) => N.id === g.id)?.selection },
                  onFilter: (N) => L(g, N)
                }, null, 8, ["placement", "input", "onFilter"]))), 128))
              ])
            ]),
            _: 1
          }, 512)
        ], 512)
      ], 8, ["to", "disabled"])),
      e.selection.length ? (m(), T("div", Ri, [
        (m(!0), T($e, null, Ne(e.selection, (g) => (m(), X(r(Oe), {
          key: g.id,
          label: g.label,
          "icon-pos": "right",
          "aria-label": "Remove " + g.label,
          size: "small",
          severity: "secondary",
          outlined: "",
          rounded: "",
          onClick: (N) => s(g.id)
        }, {
          icon: Re(() => [
            H(r(Le), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["label", "aria-label", "onClick"]))), 128)),
        e.selection.length ? (m(), X(r(Oe), {
          key: 0,
          label: "Clear filters",
          size: "small",
          text: "",
          severity: "secondary",
          onClick: $[2] || ($[2] = (g) => n("apply", []))
        })) : U("", !0)
      ])) : U("", !0)
    ], 64));
  }
});
function an(e) {
  return { key: crypto.randomUUID(), mode: "atomic", ops: e };
}
async function Bi(e, t, a) {
  const n = await e.boardRead(t, "apply", a), o = (n.outcomes ?? []).find((i) => i.status !== "applied" && i.status !== "unchanged");
  if (o) {
    const i = o.findings?.[0]?.code ?? o.error?.code ?? o.status, c = new We({ code: i, retryable: !1 }, o.status === "denied" ? 403 : 409), u = i === "version_mismatch" ? "This issue changed. Open it again to review the latest version before saving." : o.findings?.[0]?.message;
    throw u && (c.message = u), c;
  }
  if (!n.outcomes?.length) throw new We({ retryable: !0 });
  return n;
}
const Ot = 200, on = Ot - vt;
function Oi(e, t, a) {
  if (e)
    for (let n = e.length - 1; n >= 0; n--) {
      const o = e[n];
      if (o.row <= t && o.row < a) return o;
    }
}
function sn(e, t, a) {
  const n = /* @__PURE__ */ new Set();
  return [...e, ...t].filter((o) => !n.has(o.id) && !!n.add(o.id)).slice(0, a);
}
function Li(e, t) {
  let a = e.items.length === t.items.length;
  const n = e.items.map((o, i) => {
    const c = t.items[i];
    return c?.id === o.id && c.version === o.version ? c : (a = !1, o);
  });
  return a ? t.items : n;
}
function Ei(e, t) {
  return t == null ? { field: e, op: "is_null", value: !0 } : { field: e, op: "eq", value: t };
}
function Mt(e, t, a, n) {
  const o = new Map(t.filter((c) => typeof c.value == "string").map((c) => [c.value, c]));
  return [.../* @__PURE__ */ new Set([...e.statuses.map((c) => c.id), ...o.keys()])].map((c) => {
    const u = o.get(c);
    return {
      id: n ? JSON.stringify([n, c]) : c,
      state: c,
      title: e.statusLabels[c] ?? c,
      count: u?.count ?? 0,
      items: u?.items ?? [],
      after: u?.after,
      lane: n,
      asOf: a
    };
  });
}
function Fi(e, t, a) {
  if (!a) return [{ id: "", columns: Mt(e, t.groups ?? [], t.as_of) }];
  const n = /* @__PURE__ */ new Map();
  for (const i of t.groups ?? [])
    for (const c of i.groups ?? []) {
      const u = JSON.stringify(c.value ?? null), b = n.get(u) ?? { value: c.value, buckets: [] };
      b.buckets.push({ ...c, value: i.value, field: "state" }), n.set(u, b);
    }
  const o = e.fields.find((i) => i.code === a);
  return n.size ? Array.from(n, ([i, c]) => {
    const u = c.value, b = u == null ? "No " + (o?.title ?? a) : o?.options?.find((v) => v.id === u)?.label ?? String(u);
    return { id: i, title: b, columns: Mt(e, c.buckets, t.as_of, Ei(a, u)) };
  }) : [{ id: "", columns: Mt(e, [], t.as_of) }];
}
function zi(e) {
  const t = /* @__PURE__ */ new Map(), a = ue([]), n = ue(), o = ue([]), i = ue(), c = ue([void 0]), u = z(0), b = ue(), v = z(!1), s = z(!1), S = ue(/* @__PURE__ */ new Map()), B = Y(() => Kt(e.schema(), n.value)), L = Ft(), ee = ue([]), q = ue(/* @__PURE__ */ new Set());
  let $ = /* @__PURE__ */ new Map(), g = /* @__PURE__ */ new Map(), N = 0, G = 0, J = 0;
  const Ce = () => ({
    filters: a.value,
    saved: n.value,
    lanes: o.value,
    backlog: i.value,
    anchors: c.value,
    backlogIndex: u.value,
    visible: ee.value,
    subgroupLimited: s.value,
    columnEdges: $,
    rowOffsets: g,
    sequence: G
  }), ae = /* @__PURE__ */ new Map();
  let de = e.firstView;
  function Ae(C, j = !1) {
    st(C) && (ae.clear(), t.clear(), ge(), j || e.accessLost()), b.value = C;
  }
  function ge() {
    N++, L(), G = 0, n.value = void 0, ee.value = [], q.value = /* @__PURE__ */ new Set(), $ = /* @__PURE__ */ new Map(), g = /* @__PURE__ */ new Map(), o.value = [], i.value = void 0, c.value = [void 0], u.value = 0, b.value = void 0, s.value = !1, v.value = !1, S.value = /* @__PURE__ */ new Map();
  }
  const Ee = () => JSON.stringify([e.board().board_id, e.schema().generation, e.tab()]);
  re([() => e.board().board_id, () => e.schema().generation, e.tab], ([C, j, Z], [me, l, h]) => {
    C !== me && (J = 0), C !== me || j !== l ? (ae.clear(), t.clear()) : ae.set(h, Ce()), a.value = [], ge();
    const y = ae.get(Z);
    y && (a.value = y.filters, n.value = y.saved, o.value = y.lanes, i.value = y.backlog, c.value = y.anchors, u.value = y.backlogIndex, ee.value = y.visible, s.value = y.subgroupLimited, $ = y.columnEdges, g = y.rowOffsets, G = y.sequence);
  }, { flush: "sync" }), re(() => e.board().access.read, (C) => {
    C || (ae.clear(), ge());
  }, { flush: "sync" }), tt(() => {
    N++, L();
  });
  function xe(C) {
    a.value = C, ge();
  }
  function Pe(C) {
    return Math.max(G, J, C ?? 0) || void 0;
  }
  function Ie(C) {
    const j = e.tab();
    if (j !== "board" && j !== "backlog" || v.value) return;
    const Z = Math.max(J, C ?? 0), me = j === "backlog" ? !!i.value && i.value.as_of >= Z : !!o.value.length && o.value.every((l) => l.columns.every((h) => !ee.value.length || ee.value.includes(h.id) ? (h.asOf ?? 0) >= Z : !0));
    !b.value && me || ye({ minSeq: C, revalidate: !1 });
  }
  async function ye({ minSeq: C, revalidate: j } = { revalidate: !1 }, Z) {
    J = Math.max(J, C ?? 0), j && (ae.clear(), t.clear());
    const me = e.tab();
    if (me !== "board" && me !== "backlog") return;
    const l = e.board();
    if (!l.access.read) {
      ge();
      return;
    }
    const h = Ee(), y = L(), V = n.value, I = a.value, K = !j && de?.board === l.board_id && de.tab === me ? de : void 0;
    de = void 0, v.value = !0, b.value = void 0;
    try {
      const ve = e.readView?.() ?? Rt(e.work, l.board_id), ne = !j && t.get(h) || await (K?.view ?? ve(In(me)));
      if (!y()) return;
      V && Gt(l.board_id, e.schema().generation, V, I) !== Gt(l.board_id, e.schema().generation, ne, I) && (o.value = [], i.value = void 0, c.value = [void 0], u.value = 0, $.clear(), g.clear()), t.set(h, ne);
      const ce = Jt(ne, I), be = Pe(C), oe = K && !I.length ? await K.page : void 0;
      if (!y()) return;
      const ze = oe && oe.as_of >= (be ?? 0) ? oe : void 0;
      if (me === "backlog") {
        const _e = Z ?? u.value, w = c.value[_e], x = Cn, R = pt(ze ?? (I.length || ne.view.group_by ? await e.work.boardRead(l.board_id, "query", { ...ce, limit: x, after: w, min_seq: be }) : await e.work.runView(ne.view_id, { limit: x, after: w, min_seq: be })));
        if (!y()) return;
        i.value = R, u.value = _e, G = Math.max(G, R.as_of);
      } else {
        const _e = o.value.flatMap((p) => p.columns), w = _e.filter((p) => ee.value.includes(p.id) && !q.value.has(p.id)), x = ne.view.sub_group_by, R = !!_e.length && !j && !x;
        if (R && !w.length) return;
        const W = R ? zt(ce.where, { field: "state", op: "in", value: w.map((p) => p.state) }) : ce.where, fe = Math.min(Ot, Math.max($n, ...w.map((p) => p.items.length))), Me = { ...ce, where: W, group_by: "state", sub_group_by: x, limit: fe, min_seq: be };
        let Be = ze ?? (R || I.length ? await e.work.boardRead(l.board_id, "query", Me) : await e.work.runView(ne.view_id, { limit: fe, min_seq: be }));
        if (!y()) return;
        const Ve = !!x && (Be.group_limited === !0 || !!Be.group_after);
        if (Ve && (Be = await e.work.boardRead(l.board_id, "query", { ...Me, sub_group_by: void 0 }), !y()))
          return;
        pt(Be);
        const je = Fi(Kt(e.schema(), ne), Be, Ve ? void 0 : x), Je = new Map(_e.map((p) => [p.id, p])), nt = new Set(w.map((p) => p.id)), He = await Promise.all(je.map(async (p) => ({
          ...p,
          columns: await Promise.all(p.columns.map(async (f) => {
            const _ = Je.get(f.id);
            if (!_) return f;
            if (q.value.has(f.id) || R && !nt.has(f.id)) return _;
            if (j || (f.items = Li(f, _)), _.items.length <= Ot || f.count <= f.items.length) return f;
            const A = g.get(f.id) ?? 0, O = nt.has(f.id) && A >= on ? Oi($.get(f.id), A, _.items.length) : void 0, le = _.items.findIndex((D) => D.id === f.items.at(-1)?.id) + 1, se = sn(f.items, _.items.slice(le || f.items.length), f.count);
            if (!O) return { ...f, items: se, after: se.length < f.count ? _.after : void 0 };
            const pe = se.findIndex((D) => D.id === O.cursor.id) + 1 || O.row, ke = Math.min(2 * vt, _.items.length - O.row), k = pt(await e.work.boardRead(
              l.board_id,
              "query",
              Yt(ce, { ...f, after: O.cursor }, be, ke)
            )), M = sn([...se.slice(0, pe), ...k.items ?? []], se.slice(pe + ke), f.count), E = pe + ke >= se.length ? k.after : _.after;
            return { ...f, items: M, after: M.length < f.count ? E : void 0 };
          }))
        })));
        if (!y()) return;
        const d = new Map(o.value.flatMap((p) => p.columns.map((f) => [f.id, f])));
        o.value = He.map((p) => ({
          ...p,
          columns: p.columns.map((f) => {
            const _ = d.get(f.id), A = _ !== Je.get(f.id) || S.value.get(f.id) === !0;
            return _ && (A || q.value.has(f.id)) ? _ : f;
          })
        })), s.value = Ve, G = Math.max(G, Be.as_of);
      }
      n.value = ne;
    } catch (ve) {
      y() && Ae(ve, j);
    } finally {
      y() && (v.value = !1);
    }
  }
  function ie(C, j) {
    const Z = new Map(S.value);
    j === void 0 ? Z.delete(C) : Z.set(C, j), S.value = Z;
  }
  async function F(C) {
    if (S.value.get(C.id) === !0 || !C.after || !n.value) return;
    const j = N, Z = e.board().board_id, me = C.after, l = Yt(Jt(n.value, a.value), C, Pe());
    ie(C.id, !0);
    try {
      const h = pt(await e.work.boardRead(Z, "query", l));
      if (j !== N) return;
      const y = new Set(C.items.map((I) => I.id)), V = (h.items ?? []).filter((I) => !y.has(I.id));
      V.length && o.value.some((I) => I.columns.includes(C)) && $.set(C.id, [...$.get(C.id) ?? [], { row: C.items.length, cursor: me }]), o.value = o.value.map((I) => ({
        ...I,
        columns: I.columns.map((K) => K === C ? {
          ...K,
          after: h.after,
          items: [...K.items, ...V]
        } : K)
      })), G = Math.max(G, h.as_of), ie(C.id);
    } catch (h) {
      if (j !== N) return;
      ie(C.id, h), st(h) && Ae(h);
    }
  }
  function P(C, j) {
    const Z = g.get(C) ?? 0;
    return g.set(C, j), j >= on && Math.floor(j / vt) !== Math.floor(Z / vt);
  }
  function te(C) {
    return C.length ? v.value ? !0 : o.value.some((j) => j.columns.some((Z) => C.includes(Z.id) && (Z.asOf ?? 0) < J)) : !1;
  }
  async function qe(C) {
    const j = i.value;
    if (!(v.value || !j)) {
      if (C === 1) {
        if (!j.after) return;
        c.value = [...c.value.slice(0, u.value + 1), j.after];
      } else if (!u.value) return;
      await ye(void 0, u.value + C);
    }
  }
  return {
    context: B,
    lanes: o,
    backlog: i,
    backlogIndex: u,
    error: b,
    fetching: v,
    paging: S,
    subgroupLimited: s,
    visible: ee,
    held: q,
    select: xe,
    activate: Ie,
    refresh: ye,
    more: F,
    pageBacklog: qe,
    visibleRow: P,
    visibleNeedsRefresh: te
  };
}
const Ni = ["aria-label"], Vi = {
  key: 0,
  class: "kanban-view-notice",
  role: "status"
}, ji = {
  key: 4,
  class: "kanban-board-pane"
}, Wi = /* @__PURE__ */ Fe({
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
    const n = it(() => import("./BacklogEditor-ZZDvGH8U.js")), o = it(() => import("./BacklogTable-DCjsruJ4.js")), i = e, c = a, u = ue([]), b = /* @__PURE__ */ new Map(), v = z(""), s = z(), S = z(), B = z(), L = ue(), ee = ue(/* @__PURE__ */ new Set()), q = ue(), $ = ue(), g = ue(), N = Y(() => i.board.access.read && i.board.access.write), G = Y(() => Nt(i.schema.extensions, i.board.access)), J = zi({
      board: () => i.board,
      schema: () => i.schema,
      tab: () => i.route.tab,
      work: i.work,
      firstView: i.firstView,
      readView: () => i.readView,
      accessLost: () => {
        g.value = void 0, $.value = void 0, c("accessLost"), C(void 0, !0);
      }
    }), { context: Ce, lanes: ae, backlog: de, backlogIndex: Ae, error: ge, fetching: Ee, paging: xe, subgroupLimited: Pe } = J, Ie = Y(() => ae.value.find((w) => w.id === v.value) ?? ae.value[0]), ye = Y((w) => {
      if (!i.board.access.read) return;
      const x = i.schema.generation;
      if (i.route.tab !== "board") return w?.generation === x ? w : void 0;
      if (Ie.value) return { generation: x, lane: Ie.value, context: Ce.value, paging: xe.value };
    }), ie = Y(() => ae.value.some((w) => w.columns.some((x) => x.count > 0))), F = Y((w) => {
      if (i.route.tab !== "board" || !ae.value.length || u.value.length) return w;
      const x = new Map(Ce.value.statuses.map((Me) => [Me.id, Mn(Me)]));
      let R = 0, W = 0, fe = 0;
      for (const { columns: Me } of ae.value)
        for (const { count: Be, state: Ve } of Me) {
          const je = x.get(Ve);
          je !== "success" && (R += Be), je === "info" && (W += Be), je === "danger" && (fe += Be);
        }
      return `${R.toLocaleString()} open · ${W.toLocaleString()} in progress · ${fe.toLocaleString()} blocked`;
    }), P = i.usePrincipalNames?.(() => ((i.route.tab === "backlog" ? de.value?.items : Ie.value?.columns.filter((x) => J.visible.value.includes(x.id)).flatMap((x) => x.items)) ?? []).map((x) => qt(x.values.assignee)));
    let te = !0;
    tt(() => {
      te = !1;
    });
    let qe;
    function C(w, x = !1) {
      (i.invalidate ?? qe?.invalidate)?.(w, x);
    }
    t({ refresh: J.refresh, boardSummary: F }), re(() => i.board.board_id, (w, x, R) => {
      if (i.invalidate) return;
      const W = wn(async (Me) => {
        Me.revalidate && await i.revalidate?.(), te && i.board.board_id === w && await J.refresh(Me);
      });
      qe = W;
      const fe = xn(w, W);
      W.invalidate(), R(() => {
        fe(), W.stop(), qe === W && (qe = void 0);
      });
    }, { immediate: !0, flush: "sync" });
    let j = !1;
    Jn(() => {
      j = !0;
    }), Gn(() => {
      j && (j = !1, C());
    });
    let Z = !1;
    fn(() => {
      Z && !i.invalidate && C(void 0, !0), Z = !0;
    }), re([() => i.board.board_id, () => i.schema.generation], () => {
      b.clear(), u.value = [], v.value = "";
    }), re(() => i.route.tab, (w) => {
      u.value = b.get(w) ?? [], g.value = void 0, q.value = void 0, $.value = void 0, J.activate(i.sequence);
    }, { immediate: !0 }), re(() => i.schema.generation, () => C()), re(() => i.board.access.write, (w) => {
      w || (g.value = void 0, $.value = void 0);
    }), re(G, (w) => {
      const x = new Set(w.map((W) => W.id)), R = u.value.filter((W) => !W.id.includes(":") || x.has(W.id));
      R.length !== u.value.length && me(R);
    });
    function me(w) {
      b.set(i.route.tab, w), u.value = w, J.select(w.map((x) => x.selection)), J.activate(i.sequence);
    }
    function l(w) {
      const x = typeof w.state == "string" ? w.state : void 0;
      L.value = { item: w.id, status: x }, c("openIssue", w, I(w));
    }
    function h(w) {
      if (i.route.tab !== "board") return;
      const x = J.visible.value;
      J.visible.value = w, x.length && J.visibleNeedsRefresh(w.filter((R) => !x.includes(R))) && C();
    }
    function y(w) {
      const x = J.held.value;
      x.size === w.length && w.every((R) => x.has(R)) || (J.held.value = new Set(w), x.size && !w.length && C());
    }
    function V(w, x) {
      i.route.tab === "board" && J.visibleRow(w, x) && C();
    }
    re(() => i.route.issue, async (w, x) => {
      if (w || !x) return;
      const R = L.value ?? { item: x };
      await Ue(), i.route.tab === "board" && S.value?.restore(R.item, R.status), i.route.tab === "backlog" && B.value?.restore(R.item);
    });
    function I(w) {
      return P?.(qt(w.values.assignee));
    }
    async function K(w) {
      const x = await Ra(i.work, i.board.board_id, w, ["transitions"]), R = Ce.value.itemTypes.find((fe) => fe.id === x.item.type)?.process, W = Ce.value.definitions.find((fe) => fe.id === R)?.transitions;
      return { ...x, transitions: x.transitions?.filter((fe) => !W?.some((Me) => Me.id === fe.id && Me.preparer)) };
    }
    function ve(w, x) {
      const R = Ce.value.itemTypes.find((W) => W.id === w.type)?.process;
      return Ce.value.definitions.find((W) => W.id === R)?.states.find((W) => W.id === x)?.require;
    }
    async function ne(w) {
      if (!N.value) return [];
      const x = await K(w.id);
      return !x.access.write || x.item.state !== w.state ? [] : [...new Set((x.transitions ?? []).filter((R) => nn(
        x,
        { item: w.id, source: String(x.item.state), target: R.to },
        ve(w, R.to)
      )).map((R) => R.to))];
    }
    function ce(w, x) {
      const R = new Set(ee.value);
      x ? R.add(w) : R.delete(w), ee.value = R;
    }
    async function be(w) {
      if (!N.value || ee.value.has(w.item) || $.value) return { status: "rejected" };
      const x = i.board.board_id;
      ce(w.item, !0), q.value = void 0;
      try {
        const R = await K(w.item);
        if (!te || i.board.board_id !== x || !N.value) return { status: "rejected" };
        const W = nn(R, w, ve(R.item, w.target));
        if (!W) throw new Error("Work does not currently allow this move. Check the issue’s status and required fields.");
        if (W.required.length)
          return L.value = { item: w.item, status: w.source }, c("moveForm", { detail: R, plan: W }), { status: "fields" };
        const fe = await oe(an(W.operations));
        if (fe) return { status: "applied", sequence: fe.seq ?? fe.as_of };
      } catch (R) {
        i.board.board_id === x && (q.value = R);
      } finally {
        ce(w.item, !1);
      }
      return { status: "rejected" };
    }
    async function oe(w) {
      if (!N.value || $.value && $.value !== w) return;
      const x = w.ops[0].item, R = i.board.board_id;
      q.value = void 0, ce(x, !0);
      try {
        const W = await Bi(i.work, R, w);
        return !te || i.board.board_id !== R ? void 0 : ($.value = void 0, g.value = void 0, C(W.seq ?? W.as_of), W);
      } catch (W) {
        if (!te || i.board.board_id !== R) return;
        W instanceof We && W.retryable ? ($.value = w, await J.refresh()) : ($.value = void 0, st(W) && C(void 0, !0)), q.value = W;
      } finally {
        ce(x, !1);
      }
    }
    function ze(w) {
      !N.value || $.value || (q.value = void 0, g.value = w);
    }
    function _e(w) {
      w.length && oe(an(w));
    }
    return (w, x) => e.board.access.read ? ft((m(), T("section", {
      key: 0,
      class: "kanban-views",
      "aria-label": e.route.tab === "board" ? "Board" : "Backlog view"
    }, [
      ft(Q("div", {
        ref_key: "statusHost",
        ref: s,
        class: "kanban-status-host"
      }, null, 512), [
        [ht, e.route.tab === "board"]
      ]),
      e.route.tab === "board" || e.route.tab === "backlog" ? (m(), X(Ai, {
        key: 0,
        board: e.board.board_id,
        context: r(Ce),
        placements: G.value,
        selection: u.value,
        control: e.filterHost,
        onApply: me
      }, null, 8, ["board", "context", "placements", "selection", "control"])) : U("", !0),
      r(ge) || q.value && !g.value ? (m(), T("div", {
        key: 1,
        class: Ye(["kx-notice error kanban-view-notice", { "kanban-move-notice": e.route.tab === "board" && !r(ge) }]),
        role: "alert"
      }, [
        H(r(Le), {
          icon: "tabler:alert-circle",
          "aria-hidden": "true"
        }),
        Q("span", null, he(r(rt)(r(ge) || q.value).message), 1),
        r(ge) ? (m(), X(r(Oe), {
          key: 0,
          label: "Retry",
          text: "",
          size: "small",
          onClick: x[0] || (x[0] = (R) => C(void 0, !0))
        })) : U("", !0),
        $.value ? (m(), X(r(Oe), {
          key: 1,
          label: "Retry write",
          text: "",
          size: "small",
          disabled: ee.value.size > 0,
          onClick: x[1] || (x[1] = (R) => oe($.value))
        }, null, 8, ["disabled"])) : U("", !0),
        !r(ge) && !$.value ? (m(), X(r(Oe), {
          key: 2,
          text: "",
          rounded: "",
          size: "small",
          severity: "secondary",
          "aria-label": "Dismiss move message",
          onClick: x[2] || (x[2] = (R) => q.value = void 0)
        }, {
          icon: Re(() => [
            H(r(Le), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        })) : U("", !0)
      ], 2)) : U("", !0),
      r(Ee) && !Ie.value && !r(de) ? (m(), X(Sn, {
        key: 2,
        variant: e.route.tab === "board" ? "board" : "rows",
        label: "Loading issues…",
        compact: e.compact
      }, null, 8, ["variant", "compact"])) : U("", !0),
      e.route.tab === "board" && Ie.value ? (m(), T($e, { key: 3 }, [
        r(Pe) ? (m(), T("p", Vi, "Work could not load the swimlanes. Showing status columns.")) : U("", !0),
        ie.value ? U("", !0) : (m(), X(Tt, {
          key: 1,
          icon: "tabler:layout-kanban",
          role: "status",
          title: u.value.length ? "No issues match these filters." : "No issues on this board."
        }, null, 8, ["title"])),
        r(ae).length > 1 ? (m(), X(Et, {
          key: 2,
          to: s.value,
          disabled: !s.value
        }, [
          H(r(kt), {
            "model-value": Ie.value.id,
            options: r(ae),
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Swimlane",
            size: "small",
            "onUpdate:modelValue": x[3] || (x[3] = (R) => v.value = R)
          }, null, 8, ["model-value", "options"])
        ], 8, ["to", "disabled"])) : U("", !0)
      ], 64)) : U("", !0),
      ye.value ? ft((m(), T("div", ji, [
        (m(), X(Ti, {
          ref_key: "boardViewport",
          ref: S,
          key: ye.value.lane.id,
          active: e.route.tab === "board",
          columns: ye.value.lane.columns,
          context: ye.value.context,
          placements: G.value,
          writable: N.value,
          compact: e.compact,
          "pending-ids": ee.value,
          paging: ye.value.paging,
          destinations: ne,
          person: I,
          move: be,
          "open-issue-state": e.openIssueState,
          "status-host": s.value,
          frozen: !!e.route.issue,
          onVisible: h,
          onHold: y,
          onWindow: V,
          onOpen: l,
          onMore: r(J).more,
          onPrefetch: x[4] || (x[4] = (R) => c("prefetchIssue", R)),
          onCancelPrefetch: x[5] || (x[5] = (R) => c("cancelPrefetch"))
        }, null, 8, ["active", "columns", "context", "placements", "writable", "compact", "pending-ids", "paging", "open-issue-state", "status-host", "frozen", "onMore"]))
      ], 512)), [
        [ht, e.route.tab === "board"]
      ]) : U("", !0),
      (m(), X(_t, { max: 1 }, [
        e.route.tab === "backlog" && r(de) ? (m(), X(r(o), {
          key: 0,
          ref_key: "backlogTable",
          ref: B,
          page: r(de),
          "page-index": r(Ae),
          context: r(Ce),
          writable: N.value,
          "can-edit": !!e.fieldControl,
          fetching: r(Ee),
          person: I,
          "pending-ids": ee.value,
          onOpen: l,
          onPage: r(J).pageBacklog,
          onEdit: ze
        }, {
          empty: Re(() => [
            H(Tt, {
              icon: "tabler:list-details",
              role: "status",
              title: u.value.length ? "No issues match these filters." : "No issues in the backlog."
            }, null, 8, ["title"])
          ]),
          _: 1
        }, 8, ["page", "page-index", "context", "writable", "can-edit", "fetching", "pending-ids", "onPage"])) : U("", !0)
      ], 1024)),
      g.value && N.value && e.fieldControl ? (m(), X(r(n), {
        key: g.value.id,
        board: e.board.board_id,
        work: e.work,
        item: g.value,
        fields: r(Ce).fields,
        "field-control": e.fieldControl,
        pending: ee.value.has(g.value.id),
        locked: !!$.value,
        "mutation-error": q.value,
        onClose: x[6] || (x[6] = (R) => g.value = void 0),
        onApply: _e,
        onRetry: x[7] || (x[7] = (R) => $.value && oe($.value))
      }, null, 8, ["board", "work", "item", "fields", "field-control", "pending", "locked", "mutation-error"])) : U("", !0)
    ], 8, Ni)), [
      [ht, e.route.tab === "board" || e.route.tab === "backlog"]
    ]) : U("", !0);
  }
}), Di = /* @__PURE__ */ Fe({
  __name: "DrawerExtensions",
  props: {
    board: {},
    item: {},
    placements: {}
  },
  setup(e) {
    const t = e, a = Y(() => t.item && Fa(t.placements, t.item.type));
    return (n, o) => e.item && a.value ? (m(), T($e, { key: 0 }, [
      (m(!0), T($e, null, Ne(a.value.badges, (i) => (m(), X(gt, {
        key: i.id,
        placement: i,
        input: { item: r(qn)(e.item) }
      }, null, 8, ["placement", "input"]))), 128)),
      (m(!0), T($e, null, Ne(a.value.panels, (i) => (m(), X(gt, {
        key: i.id,
        placement: i,
        input: { board: e.board, item: e.item.id }
      }, null, 8, ["placement", "input"]))), 128))
    ], 64)) : U("", !0);
  }
}), rn = "/work-kanban", Ui = /* @__PURE__ */ new Set(["board", "issue"]), Hi = /^[a-z][a-z0-9_-]*$/;
function ln(e) {
  if (e)
    try {
      const t = decodeURIComponent(e);
      if (t !== "." && t !== ".." && !/[/\\\s?#]/u.test(t)) return t;
    } catch {
      return;
    }
}
function Ki(e) {
  if (!e) return { tab: "board" };
  const [t, a, ...n] = e.split("/"), o = ln(a);
  if (t !== "board" || !o) return;
  const i = n[0], c = i && !Ui.has(i) && Hi.test(i) ? i : "board", u = c === "board" ? n : n.slice(1);
  if (!u.length) return { board: o, tab: c };
  const b = ln(u[1]);
  if (u.length === 2 && u[0] === "issue" && b) return { board: o, tab: c, issue: b };
}
function Ze({ board: e, tab: t, issue: a }) {
  if (!e) return "";
  const n = "board/" + encodeURIComponent(e), o = t === "board" ? n : n + "/" + t;
  return a ? o + "/issue/" + encodeURIComponent(a) : o;
}
function un(e, t) {
  return Ze({ board: e, tab: "board", issue: t });
}
function cn(e, t) {
  const a = Ki(e);
  return a?.issue && a.tab === "board" && t && t.board === a.board ? { ...a, tab: t.tab } : a;
}
function dn(e, t, a) {
  return { board: t, tab: a.includes(e.tab) ? e.tab : "board" };
}
function Ji(e) {
  const t = Ze({ board: e.board, tab: e.tab });
  return { path: t, back: { within: t } };
}
const Gi = {
  class: "kanban-glyph-sprite",
  "aria-hidden": "true",
  focusable: "false"
}, Yi = ["id"], Xi = /* @__PURE__ */ Fe({
  __name: "GlyphSprite",
  setup(e) {
    return (t, a) => (m(), T("svg", Gi, [
      (m(!0), T($e, null, Ne(r(ja), (n) => (m(), T("symbol", {
        id: r(An)(n),
        key: n,
        viewBox: "0 0 24 24"
      }, [
        H(r(Le), {
          icon: n,
          width: "24",
          height: "24"
        }, null, 8, ["icon"])
      ], 8, Yi))), 128))
    ]));
  }
}), Zi = {
  key: 0,
  class: "kx-system-tab-count"
}, Qi = /* @__PURE__ */ Fe({
  __name: "SystemTabs",
  props: {
    value: {},
    label: {},
    items: {}
  },
  emits: ["update:value"],
  setup(e) {
    return (t, a) => (m(), X(r(ea), {
      class: "kx-system-tabs",
      "data-kx-separator": "surface",
      value: e.value,
      "onUpdate:value": a[0] || (a[0] = (n) => t.$emit("update:value", String(n)))
    }, {
      default: Re(() => [
        H(r(Qn), {
          pt: { tabList: { "aria-label": e.label } }
        }, {
          default: Re(() => [
            (m(!0), T($e, null, Ne(e.items, (n) => (m(), X(r(Zn), mn({
              key: n.value,
              value: n.value
            }, { ref_for: !0 }, n.controls ? { "aria-controls": n.controls } : {}), {
              default: Re(() => [
                Qe(he(n.label), 1),
                n.count !== void 0 ? (m(), T("b", Zi, he(n.count), 1)) : U("", !0)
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
}), eo = { class: "kanban-chrome" }, to = { class: "kx-head kanban-head" }, no = { class: "kx-head-icon" }, ao = { class: "kx-head-text" }, io = { class: "kanban-board-picker-actions" }, oo = {
  key: 0,
  role: "alert"
}, so = ["title"], ro = { class: "kx-head-actions kanban-actions" }, lo = /* @__PURE__ */ Fe({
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
    re(() => a.refreshing, (S, B, L) => {
      if (i.value = !1, !S) return;
      const ee = setTimeout(() => {
        i.value = !0;
      }, 200);
      L(() => clearTimeout(ee));
    }, { immediate: !0 });
    const c = Y(() => a.summary ?? "Track and plan issues."), u = {
      label: { class: "kanban-picker-title" },
      pcFilter: { root: { "aria-label": "Search boards" } },
      overlay: { class: "kanban-picker-overlay" },
      listContainer: { class: "kanban-picker-list" }
    };
    function b() {
      o.value?.hide(), n("create");
    }
    function v(S) {
      o.value?.hide(), n("copy", S);
    }
    function s(S) {
      a.tabs.some((B) => B.value === S) && n("tab", S);
    }
    return (S, B) => (m(), T("div", eo, [
      Q("header", to, [
        Q("div", no, [
          H(r(Le), {
            icon: "tabler:layout-kanban",
            "aria-hidden": "true"
          })
        ]),
        Q("div", ao, [
          B[6] || (B[6] = Q("h1", { class: "kanban-visually-hidden" }, "Kanban", -1)),
          H(r(kt), {
            ref_key: "picker",
            ref: o,
            "append-to": "self",
            class: "kanban-board-picker",
            filter: "",
            pt: u,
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
            "onUpdate:modelValue": B[3] || (B[3] = (L) => typeof L == "string" && n("select", L))
          }, {
            dropdownicon: Re(() => [
              H(r(Le), {
                icon: "tabler:selector",
                "aria-hidden": "true"
              })
            ]),
            footer: Re(() => [
              Q("div", io, [
                e.pageError ? (m(), T("small", oo, he(e.pageError), 1)) : U("", !0),
                e.hasMore ? (m(), X(r(Oe), {
                  key: 1,
                  type: "button",
                  size: "small",
                  text: "",
                  loading: e.paging,
                  label: e.pageError ? "Retry loading boards" : "Load more boards",
                  onClick: B[0] || (B[0] = dt((L) => n("loadMore"), ["stop"]))
                }, null, 8, ["loading", "label"])) : U("", !0),
                H(r(Oe), {
                  type: "button",
                  size: "small",
                  text: "",
                  label: "New board",
                  onClick: dt(b, ["stop"])
                }, {
                  icon: Re(() => [
                    H(r(Le), {
                      icon: "tabler:plus",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                e.active ? (m(), X(r(Oe), {
                  key: 2,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy board link",
                  onClick: B[1] || (B[1] = dt((L) => v("board"), ["stop"]))
                }, {
                  icon: Re(() => [
                    H(r(Le), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : U("", !0),
                e.issueOpen ? (m(), X(r(Oe), {
                  key: 3,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy issue link",
                  onClick: B[2] || (B[2] = dt((L) => v("issue"), ["stop"]))
                }, {
                  icon: Re(() => [
                    H(r(Le), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : U("", !0)
              ])
            ]),
            _: 1
          }, 8, ["model-value", "options", "title"]),
          Q("p", {
            class: "kx-head-sub",
            title: c.value
          }, he(c.value), 9, so)
        ]),
        Q("div", ro, [
          e.active && e.tab === "board" ? (m(), X(r(Oe), {
            key: 0,
            class: "kanban-icon-action",
            type: "button",
            text: "",
            severity: "secondary",
            "aria-label": "Compact card density",
            "aria-pressed": e.compact,
            title: e.compact ? "Show standard cards" : "Show compact cards",
            onClick: B[4] || (B[4] = (L) => n("density"))
          }, {
            icon: Re(({ class: L }) => [
              H(r(Le), {
                icon: e.compact ? "tabler:layout-list" : "tabler:layout-rows",
                class: Ye(L),
                "aria-hidden": "true"
              }, null, 8, ["icon", "class"])
            ]),
            _: 1
          }, 8, ["aria-pressed", "title"])) : U("", !0),
          It(S.$slots, "filters"),
          e.active ? (m(), X(r(Oe), {
            key: 1,
            type: "button",
            text: "",
            severity: "secondary",
            class: "kanban-icon-action",
            "aria-label": "Refresh issues",
            title: "Refresh issues",
            loading: i.value,
            disabled: e.refreshing,
            onClick: B[5] || (B[5] = (L) => n("refresh"))
          }, {
            icon: Re(({ class: L }) => [
              H(r(Le), {
                icon: "tabler:refresh",
                class: Ye(L),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["loading", "disabled"])) : U("", !0),
          It(S.$slots, "create-issue")
        ])
      ]),
      H(Qi, {
        class: "kanban-tabs",
        value: e.tab ?? "",
        label: "Work views",
        items: a.tabs.map((L) => ({ ...L, controls: e.panel })),
        "onUpdate:value": s
      }, null, 8, ["value", "items"])
    ]));
  }
});
class $t {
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
const Ln = ["board", "backlog"], uo = /* @__PURE__ */ new Set([...Ln, "issue"]);
function yt(e) {
  return e.target.slice(6);
}
function En(e, t) {
  if (!t) return [];
  const a = new Set(e?.plugins?.filter((n) => n.active).map((n) => n.plugin));
  return Nt(e?.extensions, t).filter((n) => n.slot === "board_panel" && a.has(n.plugin) && !uo.has(yt(n)));
}
function Ct(e, t) {
  return [...Ln, ...En(e, t).map(yt)];
}
const co = 3;
function fo(e, t, a, n) {
  let o = new $t(t.boards), i, c;
  const u = Ft(), b = ue([]), v = ue(), s = ue(), S = ue(), B = ue(), L = z(!1), ee = ue(), q = z(!1), $ = z(!1), g = ue(), N = z(!0), G = Y(() => Ct(s.value, v.value?.access)), J = /* @__PURE__ */ new Map();
  function Ce() {
    const F = v.value?.board_id;
    if (!(!F || !s.value))
      for (J.delete(F), J.set(F, { board: v.value, schema: s.value, readView: S.value }); J.size > co; ) J.delete(J.keys().next().value);
  }
  function ae() {
    b.value = o.boards, N.value = o.hasMore;
  }
  function de(F) {
    c !== F && (i?.(), c = F, i = F ? n(F, () => ge(!0, F)) : void 0);
  }
  function Ae() {
    v.value = void 0, s.value = void 0, S.value = void 0, B.value = void 0, de();
  }
  async function ge(F = !1, P) {
    const te = e.value, qe = u();
    if (!te) {
      Ae();
      return;
    }
    const C = P ?? te.board, j = C !== v.value?.board_id || !v.value, Z = j && !F && C ? J.get(C) : void 0;
    j && (Ce(), Ae()), Z && (v.value = Z.board, s.value = Z.schema, S.value = Z.readView, de(Z.board.board_id), te.board !== Z.board.board_id && a({ path: Ze(dn(te, Z.board.board_id, Ct(Z.schema, Z.board.access))) })), q.value = !1, ee.value = void 0, L.value = !0;
    const me = F ? new $t(t.boards) : o;
    let l;
    const h = te.tab === "board" ? "board" : te.tab === "backlog" ? "backlog" : void 0, y = me.resolve(C);
    function V(ne, ce) {
      if (!j || Z || !h) return;
      const be = ce(In(h)), oe = be.then((ze) => {
        if (qe() && e.value?.tab === h) return qa(t, h, ze);
      });
      return be.catch(() => {
      }), oe.catch(() => {
      }), { board: ne, tab: h, view: be, page: oe };
    }
    const I = C ? t.schema(C) : void 0, K = C && (j && !Z || F) ? Rt(t, C) : void 0, ve = C && K ? V(C, K) : void 0;
    I?.catch(() => {
    });
    try {
      if (l = await y, !qe()) return;
      if (o = me, ae(), !l) {
        C && J.delete(C), Ae(), q.value = !!C;
        return;
      }
      if (l.status && l.status !== "ready") {
        de(), v.value = l, s.value = void 0, S.value = void 0;
        return;
      }
      const ne = I ?? t.schema(l.board_id), ce = K ?? (j && !Z || F ? Rt(t, l.board_id) : S.value);
      B.value = ve ?? (ce && V(l.board_id, ce)), de(l.board_id);
      const be = await ne;
      if (!qe()) return;
      if (S.value = ce, v.value = l, s.value = be, !Z && (!te.board || P && te.board !== l.board_id)) {
        const oe = dn(te, l.board_id, Ct(be, l.access));
        a({ path: Ze(oe) });
      }
    } catch (ne) {
      if (!qe()) return;
      st(ne) ? (C && J.delete(C), Ae(), l && ne instanceof We && ne.status !== 401 ? o.remove(l.board_id) : o = new $t(t.boards), ae(), q.value = !0) : ee.value = ne;
    } finally {
      qe() && (L.value = !1);
    }
  }
  async function Ee() {
    if ($.value) return;
    const F = o;
    $.value = !0, g.value = void 0;
    try {
      await F.loadMore(), o === F && ae();
    } catch (P) {
      o === F && (g.value = P);
    } finally {
      $.value = !1;
    }
  }
  re([() => e.value?.board, () => !!e.value], ([F, P]) => {
    (!P || !v.value || F !== v.value.board_id) && ge();
  }, { immediate: !0 }), tt(() => {
    u(), i?.();
  });
  function xe(F) {
    !v.value || !G.value.includes(F) || a({ path: Ze({ board: v.value.board_id, tab: F }) });
  }
  function Pe(F, P = v.value?.board_id) {
    P && e.value && a({ path: un(P, F) });
  }
  let Ie;
  re(e, (F, P) => {
    Ie = P;
  }, { flush: "sync" });
  function ye() {
    const F = e.value;
    if (!F?.issue) return;
    const P = Ji(F);
    a(Ie && !Ie.issue && Ze(Ie) === P.path ? P : { path: P.path });
  }
  function ie() {
    const F = v.value, P = e.value;
    if (!F || !P) return;
    const te = { ...P, board: F.board_id };
    return {
      board: `${rn}/${Ze({ ...te, issue: void 0 })}`,
      issue: te.issue ? `${rn}/${un(F.board_id, te.issue)}` : void 0
    };
  }
  return {
    boards: b,
    board: v,
    schema: s,
    firstView: B,
    readView: S,
    allowedTabs: G,
    loading: L,
    error: ee,
    missing: q,
    paging: $,
    pagingError: g,
    hasMore: N,
    refresh: ge,
    loadMore: Ee,
    openTab: xe,
    openIssue: Pe,
    closeIssue: ye,
    links: ie,
    select: (F) => F !== v.value?.board_id ? ge(!1, F) : void 0,
    created: (F) => ge(!0, F)
  };
}
const vo = ["data-issue-full", "data-issue-open"], bo = ["inert"], mo = ["id", "aria-label"], po = {
  key: 0,
  class: "kanban-copy-status",
  role: "status"
}, ho = {
  key: 1,
  class: "kanban-notice kx-notice error",
  role: "alert"
}, go = {
  key: 2,
  class: "kanban-notice",
  role: "status"
}, yo = {
  key: 3,
  class: "kanban-notice",
  role: "status"
}, ko = {
  key: 4,
  class: "kanban-views"
}, wo = {
  key: 5,
  class: "kanban-notice",
  role: "status"
}, xo = {
  key: 0,
  class: "kanban-notice",
  role: "status"
}, So = {
  key: 0,
  class: "kanban-visually-hidden",
  role: "status"
}, Mo = /* @__PURE__ */ Fe({
  __name: "KanbanPage",
  setup(e) {
    const t = it(() => import("./CreateIssue-DJr37Muv.js")), a = it(() => import("./FieldControl-DVRMnVSH.js")), n = () => import("./IssueDrawer-S_eQF7m5.js"), o = it(n), i = it(() => import("./NewBoardDialog-D7qmMGSE.js")), c = zn(), u = Lt(), b = Nn(), v = z(), s = Y((k) => {
      const M = cn(v.value ?? c.value.route, k);
      return M?.board === k?.board && M?.tab === k?.tab && M?.issue === k?.issue ? k : M;
    });
    re(() => c.value.route, () => {
      v.value = void 0;
    }, { flush: "sync" });
    function S(k) {
      const M = cn(k.path, s.value);
      M?.board && (M.board === s.value?.board || M.board === P.value?.board_id) && (v.value = k.path), b("navigate", k);
    }
    const B = ra((k) => pn.request(k)), L = z(!1), ee = z(!1), q = z(!1), $ = z(), g = z(""), N = z(!1), G = z(!1), J = z(), Ce = z(), ae = z(), de = z(), Ae = z(), ge = z(), Ee = Y(() => {
      const k = ge.value?.openedItem;
      return k?.id === s.value?.issue ? k?.state : void 0;
    }), xe = z(), Pe = ue(), Ie = Y(() => Pe.value?.item === s.value?.issue ? Pe.value?.plan : void 0);
    let ye;
    const ie = fo(s, B, S, (k, M) => {
      const E = wn(async (Se) => {
        if (Se.revalidate && (await M(), await Ue()), ye !== E || !I.value) return;
        const we = Math.max(
          xe.value ?? 0,
          Se.minSeq ?? 0,
          Se.revalidate ? te.value?.as_of ?? 0 : 0
        ) || void 0;
        Se.revalidate && xe.value === we && ge.value?.refresh(we), xe.value = we, await Ae.value?.refresh({ ...Se, minSeq: we });
      });
      ye = E;
      const D = xn(k, E);
      return () => {
        D(), E.stop(), ye === E && (ye = void 0, xe.value = void 0, Pe.value = void 0);
      };
    }), { boards: F, board: P, schema: te, firstView: qe, readView: C, allowedTabs: j, loading: Z, error: me, missing: l, hasMore: h, paging: y, pagingError: V } = ie, I = Y(() => !!s.value && P.value?.board_id === s.value.board && !!te.value), K = Y(() => s.value && !j.value.includes(s.value.tab) ? s.value.tab : void 0), ve = z(), ne = Y(() => I.value && (s.value?.issue || ve.value === P.value?.board_id) ? P.value?.board_id : void 0), ce = ue(), be = Y(() => ce.value?.board === s.value?.board && ce.value?.item.id === s.value?.issue ? ce.value : void 0);
    let oe, ze;
    function _e() {
      clearTimeout(ze), ze = void 0;
    }
    function w(k) {
      if (_e(), s.value?.issue) return;
      const M = P.value?.board_id;
      n().catch(() => {
      }), ze = setTimeout(() => x(k, M), 80);
    }
    tt(_e), re(() => s.value?.tab, _e);
    function x(k, M = P.value?.board_id) {
      if (!M || M !== P.value?.board_id) return;
      const E = P.value.access.write;
      if (oe?.board === M && oe.issue === k && oe.writable === E && oe.sequence === xe.value) return;
      const D = ma(B, M, k, E, xe.value), Se = { board: M, issue: k, writable: E, sequence: xe.value, result: D };
      oe = Se, D.catch(() => {
        oe === Se && (oe = void 0);
      });
    }
    function R(k, M, E, D) {
      const Se = oe;
      if (Se?.board === k && Se.issue === M && Se.writable === E && Se.sequence === D)
        return Se.result;
    }
    function W(k, M) {
      _e(), x(k, M), ie.openIssue(k, M);
    }
    function fe(k, M) {
      P.value && (ce.value = { board: P.value.board_id, item: k, assignee: M }), W(k.id);
    }
    re([ne, () => s.value?.issue], ([k, M]) => {
      k && M ? x(M, k) : (_e(), ce.value = void 0);
    }, { flush: "sync" }), re(() => P.value?.board_id, () => {
      oe = void 0;
    }), re(() => I.value && P.value?.board_id, (k, M, E) => {
      if (!k) return;
      const D = ae.value?.ownerDocument.defaultView;
      if (!D?.requestIdleCallback) return;
      let Se = 0, we = !0;
      const Te = D.requestAnimationFrame(() => {
        Se = D.requestIdleCallback(() => {
          n().then(() => {
            we && (ve.value = k);
          }, () => {
          });
        }, { timeout: 600 });
      });
      E(() => {
        we = !1, D.cancelAnimationFrame(Te), D.cancelIdleCallback(Se);
      });
    });
    const Me = /* @__PURE__ */ new Map();
    re(() => P.value?.board_id, () => Me.clear()), ba({
      board: Y(() => P.value?.board_id),
      schema: te,
      resolve(k) {
        const M = P.value?.board_id;
        if (!M) return Promise.reject(new Error("No board is open."));
        let E = Me.get(k);
        return E || (E = B.boardRead(M, "get", { item: { key: k } }).then((D) => D.item.id), E.catch(() => Me.delete(k)), Me.set(k, E)), E;
      }
    });
    const Be = Y(() => P.value ? Nt(te.value?.extensions, P.value.access) : []), Ve = Y(() => En(te.value, P.value?.access)), je = Y(() => Ve.value.find((k) => yt(k) === s.value?.tab)), Je = { board: "Board", backlog: "Backlog" }, nt = Y(() => j.value.map((k) => ({
      value: k,
      label: Je[k] ?? Ve.value.find((M) => yt(M) === k)?.title ?? k
    })));
    re(s, () => {
      G.value = !1, g.value = "";
    }), re(() => s.value?.issue, (k) => {
      k !== Pe.value?.item && (Pe.value = void 0);
    });
    let He;
    re(() => s.value?.issue, (k, M) => {
      if (k && !M) {
        const E = ae.value?.getRootNode();
        let D = E instanceof ShadowRoot || E instanceof Document ? E.activeElement : void 0;
        if (D && ae.value?.contains(D)) {
          for (; D.shadowRoot?.activeElement; ) D = D.shadowRoot.activeElement;
          D instanceof HTMLElement && (He = D);
        }
      } else if (!k) {
        const E = He;
        He = void 0, Ue(() => {
          E?.isConnected && E.focus({ preventScroll: !0 });
        });
      }
    }, { flush: "sync" }), re(() => P.value?.board_id, () => {
      q.value = !1, $.value = void 0;
    });
    let d = !1;
    fn(() => {
      d && (ye ? p(void 0, !0) : ie.refresh(!0)), d = !0;
    });
    function p(k, M = !1) {
      ye?.invalidate(k, M);
    }
    function f() {
      ye ? p(void 0, !0) : ie.refresh(!0);
    }
    function _(k) {
      st(k) && p(void 0, !0);
    }
    function A({ detail: k, plan: M }) {
      Pe.value = { item: k.item.id, plan: M }, fe(k.item);
    }
    function O(k) {
      const { id: M, key: E, type: D, state: Se, version: we } = k;
      return { id: M, key: E, type: D, state: Se, version: we, values: { title: la(k) } };
    }
    function le(k, M) {
      p(M), W(k);
    }
    function se() {
      $.value = P.value?.board_id, q.value = !0;
    }
    function pe() {
      ee.value = !0, L.value = !0;
    }
    async function ke(k) {
      const M = ie.links()?.[k];
      if (M)
        try {
          await navigator.clipboard.writeText(new URL(M, document.baseURI).href), g.value = k === "board" ? "Board link copied." : "Issue link copied.";
        } catch {
          g.value = "Could not copy the link.";
        }
    }
    return (k, M) => (m(), T("section", {
      ref_key: "surface",
      ref: J,
      class: "kanban-page",
      "aria-label": "Kanban",
      "data-issue-full": G.value,
      "data-issue-open": !!(ge.value && s.value?.issue)
    }, [
      H(lo, {
        boards: r(F),
        active: r(P),
        summary: Ae.value?.boardSummary,
        tab: s.value?.tab,
        tabs: nt.value,
        panel: r(u),
        "has-more": r(h),
        paging: r(y),
        "page-error": r(V) ? r(rt)(r(V)).message : void 0,
        "issue-open": !!s.value?.issue,
        compact: N.value,
        refreshing: r(Z),
        onSelect: r(ie).select,
        onLoadMore: r(ie).loadMore,
        onCreate: pe,
        onCopy: ke,
        onTab: r(ie).openTab,
        onDensity: M[1] || (M[1] = (E) => N.value = !N.value),
        onRefresh: f
      }, vn({ _: 2 }, [
        I.value && (s.value?.tab === "board" || s.value?.tab === "backlog") ? {
          name: "filters",
          fn: Re(() => [
            Q("div", {
              ref_key: "filterHost",
              ref: de,
              class: "kanban-filter-host"
            }, null, 512)
          ]),
          key: "0"
        } : void 0,
        I.value && r(P) && r(te) && r(P).access.write ? {
          name: "create-issue",
          fn: Re(() => [
            H(r(Oe), {
              type: "button",
              label: "Create issue",
              onClick: se
            }, {
              icon: Re(({ class: E }) => [
                H(r(Le), {
                  icon: "tabler:plus",
                  class: Ye(E),
                  "aria-hidden": "true"
                }, null, 8, ["class"])
              ]),
              _: 1
            }),
            $.value === r(P).board_id ? (m(), X(r(t), {
              visible: q.value,
              "onUpdate:visible": M[0] || (M[0] = (E) => q.value = E),
              key: r(P).board_id,
              board: r(P),
              schema: r(te),
              work: r(B),
              onCreated: le,
              onDenied: _
            }, null, 8, ["visible", "board", "schema", "work"])) : U("", !0)
          ]),
          key: "1"
        } : void 0
      ]), 1032, ["boards", "active", "summary", "tab", "tabs", "panel", "has-more", "paging", "page-error", "issue-open", "compact", "refreshing", "onSelect", "onLoadMore", "onTab"]),
      Q("div", {
        ref_key: "body",
        ref: Ce,
        class: "kanban-body"
      }, [
        Q("div", {
          ref_key: "main",
          ref: ae,
          class: "kanban-main",
          inert: G.value || void 0
        }, [
          Q("div", {
            id: r(u),
            class: "kanban-content",
            role: "tabpanel",
            "aria-label": s.value?.tab ?? "Board"
          }, [
            g.value && !s.value?.issue ? (m(), T("div", po, he(g.value), 1)) : U("", !0),
            r(me) ? (m(), T("div", ho, [
              H(r(Le), {
                icon: "tabler:alert-circle",
                "aria-hidden": "true"
              }),
              Q("span", null, he(r(rt)(r(me)).message), 1),
              H(r(Oe), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: M[2] || (M[2] = (E) => r(ye) ? f() : r(ie).refresh(!0))
              })
            ])) : U("", !0),
            s.value ? r(l) ? (m(), T("div", yo, "This board is no longer available in Kanban.")) : !I.value && r(Z) ? (m(), T("div", ko, [
              H(Sn, {
                variant: s.value.tab === "board" ? "board" : "rows",
                label: "Loading boards…",
                compact: N.value
              }, null, 8, ["variant", "compact"])
            ])) : r(P) && !r(te) && !r(me) ? (m(), T("div", wo, [
              M[8] || (M[8] = Qe(" Work has not finished setting up this board. ", -1)),
              H(r(Oe), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: M[3] || (M[3] = (E) => r(ie).refresh(!0))
              })
            ])) : !r(P) && !r(me) ? (m(), X(Tt, {
              key: 6,
              role: "status",
              icon: "tabler:layout-kanban",
              title: "No Kanban boards are available.",
              cta: "New board",
              "cta-icon": "tabler:plus",
              onCta: pe
            })) : I.value && s.value && r(P) && r(te) ? (m(), T($e, { key: 7 }, [
              (m(), X(_t, { max: 3 }, [
                (m(), X(r(Wi), {
                  ref_key: "views",
                  ref: Ae,
                  key: r(P).board_id,
                  board: r(P),
                  schema: r(te),
                  route: s.value,
                  work: r(B),
                  "first-view": r(qe),
                  "read-view": r(C),
                  sequence: xe.value,
                  "field-control": r(a),
                  "use-principal-names": r(va),
                  invalidate: p,
                  compact: N.value,
                  "filter-host": de.value,
                  "open-issue-state": Ee.value,
                  onOpenIssue: fe,
                  onMoveForm: A,
                  onPrefetchIssue: w,
                  onCancelPrefetch: _e
                }, null, 8, ["board", "schema", "route", "work", "first-view", "read-view", "sequence", "field-control", "use-principal-names", "compact", "filter-host", "open-issue-state"]))
              ], 1024)),
              K.value ? (m(), T("div", xo, " This view is not enabled for this board. ")) : (m(), X(_t, {
                key: r(P).board_id,
                max: 2
              }, [
                je.value ? (m(), X(ya, {
                  key: je.value.id,
                  placement: je.value,
                  board: r(P),
                  sequence: xe.value,
                  onOpen: W,
                  onChanged: p
                }, null, 8, ["placement", "board", "sequence"])) : U("", !0)
              ], 1024))
            ], 64)) : U("", !0) : (m(), T("div", go, "This Kanban link is not valid."))
          ], 8, mo)
        ], 8, bo),
        s.value?.issue ? (m(), T("div", So, he(g.value), 1)) : U("", !0),
        I.value && s.value && r(P) && r(te) ? (m(), T($e, { key: 1 }, [
          ne.value ? (m(), X(r(o), {
            ref_key: "drawer",
            ref: ge,
            key: ne.value,
            board: r(P),
            schema: r(te),
            work: r(B),
            surface: Ce.value,
            "initial-issue": R,
            issue: s.value.issue,
            "summary-item": be.value?.item,
            "summary-assignee": be.value?.assignee,
            sequence: xe.value,
            "planned-move": Ie.value,
            "full-page": G.value,
            "copy-status": g.value,
            onClose: r(ie).closeIssue,
            onOpen: W,
            onChanged: p,
            onDenied: _,
            onCopy: M[4] || (M[4] = (E) => ke("issue")),
            onMoveFinished: M[5] || (M[5] = (E) => Pe.value = void 0),
            onFullPage: M[6] || (M[6] = (E) => G.value = E)
          }, {
            extensions: Re(({ issue: E }) => [
              H(r(Di), {
                board: r(P).board_id,
                item: O(E),
                placements: Be.value
              }, null, 8, ["board", "item", "placements"])
            ]),
            _: 1
          }, 8, ["board", "schema", "work", "surface", "issue", "summary-item", "summary-assignee", "sequence", "planned-move", "full-page", "copy-status", "onClose"])) : U("", !0)
        ], 64)) : U("", !0)
      ], 512),
      H(Xi),
      ee.value ? (m(), X(r(i), {
        key: 0,
        visible: L.value,
        "onUpdate:visible": M[7] || (M[7] = (E) => L.value = E),
        work: r(B),
        onCreated: r(ie).created
      }, null, 8, ["visible", "work", "onCreated"])) : U("", !0)
    ], 8, vo));
  }
}), $o = { rootComponent: Mo, plugins: [Vn] }, es = /* @__PURE__ */ Object.freeze(/* @__PURE__ */ Object.defineProperty({
  __proto__: null,
  config: $o
}, Symbol.toStringTag, { value: "Module" }));
export {
  ot as A,
  Jo as B,
  Ho as C,
  Ft as D,
  Xo as E,
  oa as F,
  Fo as G,
  rt as H,
  Ra as I,
  Ga as J,
  Yo as K,
  es as L,
  We as W,
  Qi as _,
  Go as a,
  Qo as b,
  jo as c,
  fa as d,
  va as e,
  ua as f,
  Ua as g,
  un as h,
  No as i,
  st as j,
  rn as k,
  At as l,
  qt as m,
  Uo as n,
  Ko as o,
  Pt as p,
  Zo as q,
  Vo as r,
  Wo as s,
  la as t,
  zo as u,
  Do as v,
  Xa as w,
  Sn as x,
  Mn as y,
  ma as z
};
