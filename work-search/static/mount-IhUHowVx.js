import { u as ve, a as me, b as pe, P as he } from "./wc-runtime-CLKG-yG7.js";
import { defineComponent as B, openBlock as u, createElementBlock as h, createElementVNode as b, toDisplayString as _, Fragment as ye, renderList as be, createBlock as $, unref as a, createVNode as g, renderSlot as ke, createTextVNode as _e, createCommentVNode as w, createSlots as ge, withCtx as A, normalizeClass as we, shallowRef as E, ref as V, onScopeDispose as $e, shallowReactive as xe, watch as P, computed as D, useId as Se, withModifiers as Ce } from "vue";
import L from "primevue/button";
import { api as Q } from "@wippy-fe/proxy";
import Ae from "primevue/skeleton";
import { Icon as H } from "@iconify/vue";
import qe from "primevue/inputtext";
import Re from "primevue/select";
import O from "primevue/column";
import Ie from "primevue/datatable";
import Ve from "primevue/tag";
function X() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
class x extends Error {
  constructor(t, s, n) {
    super(t.message ?? t.error ?? `${s} failed`), this.name = "ApiError", this.kind = t.kind, this.details = t.details, this.retryable = t.retryable, this.status = n;
  }
}
function U(e) {
  return typeof e == "object" && e !== null && !Array.isArray(e);
}
function ee(e, t, s) {
  return new x({
    message: typeof e.message == "string" ? e.message : void 0,
    error: typeof e.error == "string" ? e.error : void 0,
    kind: typeof e.kind == "string" ? e.kind : void 0,
    details: U(e.details) ? e.details : void 0,
    retryable: typeof e.retryable == "boolean" ? e.retryable : void 0
  }, t, s);
}
function Te(e, t) {
  if (e instanceof x) return e;
  if (U(e) && U(e.response) && U(e.response.data)) {
    const { data: s, status: n } = e.response;
    return ee(s, t, typeof n == "number" ? n : void 0);
  }
  return e instanceof Error ? e : new x({ kind: "UNAVAILABLE" }, t);
}
async function Ee(e, t) {
  let s;
  try {
    s = (await e()).data;
  } catch (n) {
    throw Te(n, t);
  }
  if (s?.success === !0 && s.data !== void 0) return s.data;
  throw s?.success === !1 ? ee(s, t) : new x({ kind: "INTERNAL", message: `${t}: invalid response envelope`, details: { code: "response_envelope_invalid" } }, t);
}
const te = "/api/v1/work";
function se(e, t, s) {
  return Ee(() => Q.post(e, t), s);
}
function M(e, t, s, n) {
  return se(`${te}/boards/${encodeURIComponent(e)}/${t}`, s, n);
}
function Pe(e) {
  return M(e, "get_schema", {}, "Board schema");
}
function Le(e, t) {
  return M(e, "list_views", { limit: 20, after: t }, "Saved searches");
}
function ae(e, t) {
  if (e.reindexing) throw new x({ details: { code: "work_read_incomplete" }, retryable: !0 }, t, 503);
  return { rows: e.items ?? [], after: e.after, incomplete: e.incomplete === !0 };
}
async function Ne(e, t) {
  return ae(await M(e, "query", t, "Search"), "Search");
}
async function Be(e, t) {
  return ae(await se(`${te}/views/${encodeURIComponent(e)}/run`, t, "Saved search"), "Saved search");
}
async function ze(e) {
  const { data: t } = await Q.post("/api/v1/principals/resolve", { refs: e });
  return t?.success && Array.isArray(t.principals) ? t.principals : [];
}
const Oe = 20;
function j(e) {
  const t = e.values.title ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function ne(e, t, s) {
  return e.processes.find((o) => o.id === e.item_types.find((d) => d.id === t.type)?.process)?.states.find((o) => o.id === s);
}
function Ue(e, t) {
  const s = (n) => ne(e, t, n)?.name ?? n.replaceAll("_", " ");
  return typeof t.state == "string" ? s(t.state) : Object.values(t.state).map(s).join(", ");
}
function je(e, t) {
  const s = typeof t.state == "string" ? ne(e, t, t.state) : void 0;
  return s?.id === "blocked" ? "danger" : s?.category === "completed" || s?.category === "done" || s?.id === "done" ? "success" : s?.category === "started" ? "info" : "secondary";
}
function De(e) {
  return (Array.isArray(e.views) ? e.views : []).filter((s) => s.view && !s.view.group_by);
}
function K(e, t, s) {
  const n = e.trim(), o = { limit: Oe, ...s === void 0 ? {} : { after: s } };
  if (t) return { view: t.view_id, crossBoard: t.view?.boards !== void 0, body: o };
  if (n) return { body: { ...o, where: { match: n } } };
}
function re(e) {
  return e instanceof x && [401, 403, 404].includes(e.status ?? 0);
}
const Z = {
  search_indexing: "Search is indexing this board. Try again when the index is ready.",
  search_unavailable: "Search is unavailable on this board.",
  search_candidates_limit: "Refine your search to narrow the number of matching issues.",
  stale_view: "This saved view changed. Select it again to refresh the results.",
  work_read_incomplete: "Work is updating this board. Try again in a moment.",
  permission_denied: "You do not have permission to make this change."
};
function N(e) {
  const t = e instanceof x ? e.details?.code : void 0, s = typeof t == "string" && /^[a-zA-Z0-9_]+$/.test(t) ? t : void 0;
  if (s && Object.hasOwn(Z, s)) return { code: s, message: Z[s] };
  const n = e instanceof x ? e.status : void 0, o = n === 403 ? "You do not have access to do that." : n === 404 ? "That board or issue is no longer available." : e instanceof x ? "Work could not complete the request. Try again." : "Could not reach Work. Check your connection and try again.";
  return { code: s, message: o };
}
const Me = {
  class: "search-skeleton",
  role: "status"
}, We = { class: "search-visually-hidden" }, oe = /* @__PURE__ */ B({
  __name: "RowsSkeleton",
  props: {
    label: {},
    rows: { default: 5 }
  },
  setup(e) {
    return (t, s) => (u(), h("div", Me, [
      b("span", We, _(e.label), 1),
      (u(!0), h(ye, null, be(e.rows, (n) => (u(), $(a(Ae), {
        key: n,
        animation: "none",
        height: "28px",
        "aria-hidden": "true"
      }))), 128))
    ]));
  }
}), Ye = { class: "kx-empty" }, Fe = { class: "kx-empty-ico" }, He = { class: "kx-empty-title" }, Ke = {
  key: 0,
  class: "kx-empty-sub"
}, Ze = /* @__PURE__ */ B({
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
    return (t, s) => (u(), h("div", Ye, [
      b("div", Fe, [
        g(a(H), {
          icon: e.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      b("div", He, _(e.title), 1),
      e.hint || t.$slots.hint ? (u(), h("p", Ke, [
        ke(t.$slots, "hint", {}, () => [
          _e(_(e.hint), 1)
        ])
      ])) : w("", !0),
      e.cta ? (u(), $(a(L), {
        key: 1,
        label: e.cta,
        onClick: s[0] || (s[0] = (n) => t.$emit("cta"))
      }, ge({ _: 2 }, [
        e.ctaIcon ? {
          name: "icon",
          fn: A(({ class: n }) => [
            g(a(H), {
              icon: e.ctaIcon,
              class: we(n),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : w("", !0)
    ]));
  }
});
function G(e, t, s) {
  const n = E([]), o = E(), d = E(), f = V(!1), c = V(!1), i = V(!1), l = X();
  let r = !1;
  function p() {
    l(), n.value = [], o.value = void 0, d.value = void 0, f.value = !1, c.value = !1, i.value = !1;
  }
  async function k(q = !1) {
    const T = q ? o.value : void 0;
    if (q && (i.value || T === void 0)) return;
    const S = l();
    r = q, i.value = !0, d.value = void 0;
    try {
      const y = await e(T);
      if (!S()) return;
      const R = new Map((q ? n.value : []).map((C) => [t(C), C]));
      for (const C of y.rows) R.set(t(C), C);
      n.value = Array.from(R.values()), o.value = y.after, c.value = y.incomplete === !0, f.value = !0;
    } catch (y) {
      if (!S()) return;
      re(y) && (n.value = [], o.value = void 0, f.value = !1, c.value = !1, s?.(y)), d.value = y;
    } finally {
      S() && (i.value = !1);
    }
  }
  return $e(p), { rows: n, after: o, error: d, pending: i, loaded: f, incomplete: c, reset: p, load: k, retry: () => k(r) };
}
function ie(e) {
  if (e && typeof e == "object" && "kind" in e && "id" in e && typeof e.kind == "string" && typeof e.id == "string") return { kind: e.kind, id: e.id };
}
function J(e) {
  const t = typeof e == "string" ? { kind: "user", id: e } : ie(e);
  if (t?.id && (t.kind === "user" || t.kind === "group")) return { type: t.kind, id: t.id };
}
function Ge(e) {
  const t = xe(/* @__PURE__ */ new Map()), s = (o) => o.type + ":" + o.id, n = /* @__PURE__ */ new Set();
  return P(e, async (o) => {
    const d = /* @__PURE__ */ new Map();
    for (const c of o) {
      const i = J(c);
      i && !t.has(s(i)) && !n.has(s(i)) && d.set(s(i), i);
    }
    const f = Array.from(d.keys());
    for (const c of f) n.add(c);
    for (let c = 0; c < f.length; c += 50) {
      const i = f.slice(c, c + 50);
      try {
        for (const l of await ze(i.map((r) => d.get(r))))
          i.includes(s(l)) && l.label && l.label !== l.id && t.set(s(l), l.label);
      } catch {
      } finally {
        for (const l of i) n.delete(l);
      }
    }
  }, { immediate: !0 }), (o) => {
    const d = J(o);
    return d ? t.get(s(d)) : void 0;
  };
}
const Je = ["aria-label", "title", "onClick"], Qe = { class: "search-issue-key" }, Xe = {
  dir: "auto",
  class: "search-issue-title"
}, et = { class: "search-issue-type" }, tt = { key: 0 }, st = {
  key: 1,
  class: "search-empty-value",
  "aria-label": "No priority"
}, at = { key: 0 }, nt = {
  key: 1,
  class: "search-empty-value",
  "aria-label": "Unassigned"
}, rt = /* @__PURE__ */ B({
  __name: "SearchResults",
  props: {
    rows: {},
    schema: {}
  },
  emits: ["open"],
  setup(e, { emit: t }) {
    const s = e, n = t, o = D(() => s.schema.fields.find((i) => i.code === "priority")?.options ?? []), d = Ge(() => s.rows.map((i) => i.values.assignee));
    function f(i) {
      const l = i.values.priority;
      return typeof l == "string" ? o.value.find((r) => r.id === l)?.label ?? l : void 0;
    }
    function c(i) {
      return s.schema.item_types.find((l) => l.id === i.type)?.title ?? i.type;
    }
    return (i, l) => (u(), $(a(Ie), {
      value: e.rows,
      "data-key": "id",
      size: "small",
      class: "search-results-table",
      pt: { table: { "aria-label": "Search results" } }
    }, {
      default: A(() => [
        g(a(O), { header: "Issue" }, {
          body: A(({ data: r }) => [
            b("button", {
              type: "button",
              class: "search-issue-link kx-focus-outline",
              "aria-label": r.key + " " + a(j)(r),
              title: a(j)(r),
              onClick: (p) => n("open", r.id)
            }, [
              b("span", Qe, _(r.key), 1),
              b("span", Xe, _(a(j)(r)), 1),
              b("small", et, _(c(r)), 1)
            ], 8, Je)
          ]),
          _: 1
        }),
        g(a(O), {
          header: "Status",
          "header-class": "search-result-status",
          "body-class": "search-result-status"
        }, {
          body: A(({ data: r }) => [
            g(a(Ve), {
              value: a(Ue)(e.schema, r),
              severity: a(je)(e.schema, r),
              class: "kx-tag-sm"
            }, null, 8, ["value", "severity"])
          ]),
          _: 1
        }),
        g(a(O), {
          header: "Priority",
          "header-class": "search-result-extra",
          "body-class": "search-result-extra"
        }, {
          body: A(({ data: r }) => [
            f(r) ? (u(), h("span", tt, _(f(r)), 1)) : (u(), h("span", st, "—"))
          ]),
          _: 1
        }),
        g(a(O), {
          header: "Assignee",
          "header-class": "search-result-extra",
          "body-class": "search-result-extra"
        }, {
          body: A(({ data: r }) => [
            a(ie)(r.values.assignee) ? (u(), h("span", at, _(a(d)(r.values.assignee) ?? "Person unavailable"), 1)) : (u(), h("span", nt, "—"))
          ]),
          _: 1
        })
      ]),
      _: 1
    }, 8, ["value"]));
  }
}), ot = {
  class: "search-panel",
  "aria-label": "Work issue search"
}, it = { class: "search-controls" }, lt = ["for"], ct = ["for"], ut = {
  key: 0,
  role: "alert"
}, dt = ["aria-busy"], ft = {
  key: 0,
  class: "kx-notice error search-failure",
  role: "alert"
}, vt = { key: 0 }, mt = {
  key: 2,
  class: "kx-notice",
  role: "status"
}, pt = /* @__PURE__ */ B({
  __name: "SearchPanel",
  props: {
    board: {},
    schema: {},
    sequence: {}
  },
  emits: ["open", "denied"],
  setup(e, { expose: t, emit: s }) {
    const n = e, o = s, d = Se(), f = V(""), c = V(), i = (m) => o("denied", m), l = G(async (m) => {
      const v = await Le(n.board, m);
      return { rows: De(v), after: v.after };
    }, (m) => m.view_id, i), { rows: r, error: p, after: k, pending: q } = l, T = D(() => r.value.find((m) => m.view_id === c.value)), S = D(() => K(f.value, T.value)), y = G(async (m) => {
      const v = K(f.value, T.value, m);
      return v ? v.view ? Be(v.view, v.crossBoard ? v.body : { ...v.body, ...F() }) : Ne(n.board, { ...v.body, ...F() }) : { rows: [] };
    }, (m) => m.id, i), { rows: R, after: C, error: z, loaded: W, pending: Y, incomplete: le } = y;
    function F() {
      return n.sequence === void 0 ? {} : { min_seq: n.sequence };
    }
    function ce(m) {
      f.value = m ?? "", c.value = void 0;
    }
    function ue(m) {
      c.value = m ?? void 0, m && (f.value = "");
    }
    function de() {
      return Promise.all([l.load(), S.value ? y.load() : void 0]);
    }
    return t({ refresh: de }), P(() => n.board, () => {
      f.value = "", c.value = void 0, l.reset(), l.load();
    }, { immediate: !0 }), P([() => f.value.trim(), c, () => n.board], (m, v, I) => {
      if (y.reset(), !S.value) return;
      const fe = setTimeout(y.load, c.value ? 0 : 220);
      I(() => clearTimeout(fe));
    }), P(() => n.sequence, () => {
      S.value && W.value && y.load();
    }), (m, v) => (u(), h("section", ot, [
      b("div", it, [
        b("div", null, [
          b("label", {
            for: a(d) + "-query"
          }, "Search issues", 8, lt),
          g(a(qe), {
            id: a(d) + "-query",
            type: "search",
            "model-value": f.value,
            placeholder: "Key, title, or description",
            fluid: "",
            "onUpdate:modelValue": ce
          }, null, 8, ["id", "model-value"])
        ]),
        b("div", null, [
          b("label", {
            for: a(d) + "-views"
          }, "Saved search", 8, ct),
          g(a(Re), {
            "input-id": a(d) + "-views",
            "model-value": c.value,
            options: a(r),
            "option-label": "title",
            "option-value": "view_id",
            "aria-busy": a(q),
            placeholder: "Choose a saved search",
            "show-clear": "",
            fluid: "",
            "onUpdate:modelValue": ue
          }, {
            footer: A(() => [
              a(p) ? (u(), h("span", ut, "Could not load saved searches.")) : w("", !0),
              a(k) || a(p) ? (u(), $(a(L), {
                key: 1,
                type: "button",
                text: "",
                size: "small",
                label: a(p) ? "Retry" : "Load more saved searches",
                onClick: v[0] || (v[0] = Ce((I) => a(p) ? a(l).retry() : a(l).load(!0), ["stop"]))
              }, null, 8, ["label"])) : w("", !0)
            ]),
            _: 1
          }, 8, ["input-id", "model-value", "options", "aria-busy"])
        ])
      ]),
      S.value ? (u(), h("div", {
        key: 0,
        class: "search-results",
        "aria-busy": a(Y)
      }, [
        a(z) ? (u(), h("div", ft, [
          b("span", null, _(a(N)(a(z)).message), 1),
          a(N)(a(z)).code ? (u(), h("small", vt, _(a(N)(a(z)).code), 1)) : w("", !0),
          g(a(L), {
            type: "button",
            label: "Retry search",
            text: "",
            size: "small",
            onClick: v[1] || (v[1] = (I) => a(y).retry())
          })
        ])) : a(W) ? a(le) ? (u(), h("p", mt, "Search returned partial results. Try a narrower search.")) : a(R).length ? w("", !0) : (u(), $(Ze, {
          key: 3,
          icon: "tabler:search",
          title: "No matching issues.",
          role: "status"
        })) : (u(), $(oe, {
          key: 1,
          label: "Searching issues…"
        })),
        a(R).length ? (u(), $(rt, {
          key: 4,
          rows: a(R),
          schema: e.schema,
          onOpen: v[2] || (v[2] = (I) => o("open", I))
        }, null, 8, ["rows", "schema"])) : w("", !0),
        a(C) ? (u(), $(a(L), {
          key: 5,
          type: "button",
          severity: "secondary",
          outlined: "",
          size: "small",
          label: "Load more",
          loading: a(Y),
          onClick: v[3] || (v[3] = (I) => a(y).load(!0))
        }, null, 8, ["loading"])) : w("", !0)
      ], 8, dt)) : w("", !0)
    ]));
  }
}), ht = { class: "search-root" }, yt = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, bt = /* @__PURE__ */ B({
  __name: "SearchRoot",
  setup(e) {
    const t = ve(), s = me(), n = E(), o = E(), d = V(), f = X();
    async function c() {
      const r = t.value.boardId, p = f();
      if (o.value = void 0, !r) {
        n.value = void 0;
        return;
      }
      try {
        const k = await Pe(r);
        p() && (n.value = k.compiled);
      } catch (k) {
        if (!p()) return;
        o.value = k, re(k) && i(k);
      }
    }
    function i(r) {
      s("error", { message: N(r).message });
    }
    let l = !1;
    return pe(async () => {
      await c(), l && await d.value?.refresh(), l = !0;
    }), P(() => t.value.boardId, (r, p) => {
      r !== p && (n.value = void 0, c());
    }), (r, p) => (u(), h("div", ht, [
      o.value ? (u(), h("div", yt, [
        b("span", null, _(a(N)(o.value).message), 1),
        g(a(L), {
          type: "button",
          label: "Retry",
          size: "small",
          text: "",
          onClick: c
        })
      ])) : !n.value && a(t).boardId ? (u(), $(oe, {
        key: 1,
        label: "Loading search…"
      })) : n.value && a(t).boardId ? (u(), $(pt, {
        key: 2,
        ref_key: "panel",
        ref: d,
        board: a(t).boardId,
        schema: n.value,
        sequence: a(t).sequence,
        onOpen: p[0] || (p[0] = (k) => a(s)("issue-open", { itemId: k })),
        onDenied: i
      }, null, 8, ["board", "schema", "sequence"])) : w("", !0)
    ]));
  }
}), It = { rootComponent: bt, plugins: [he] };
export {
  It as config
};
