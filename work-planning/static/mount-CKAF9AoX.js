import { u as xe, a as Se, b as Ae, P as qe } from "./wc-runtime-CLKG-yG7.js";
import { defineComponent as Q, openBlock as o, createElementBlock as g, createElementVNode as k, toDisplayString as C, Fragment as Z, renderList as G, createBlock as w, unref as i, shallowRef as E, ref as D, onScopeDispose as pe, useId as Le, computed as T, watch as j, withCtx as N, createTextVNode as Re, createVNode as L, createCommentVNode as f } from "vue";
import W from "primevue/button";
import { api as Pe } from "@wippy-fe/proxy";
import We from "primevue/skeleton";
import Ne from "primevue/accordion";
import Ie from "primevue/accordioncontent";
import ze from "primevue/accordionheader";
import Be from "primevue/accordionpanel";
import ve from "primevue/tag";
import Te from "primevue/dialog";
import De from "primevue/select";
import F from "primevue/column";
import Ee from "primevue/datatable";
function te() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
class B extends Error {
  constructor(t, n, s) {
    super(t.message ?? t.error ?? `${n} failed`), this.name = "ApiError", this.kind = t.kind, this.details = t.details, this.retryable = t.retryable, this.status = s;
  }
}
function Y(e) {
  return typeof e == "object" && e !== null && !Array.isArray(e);
}
function me(e, t, n) {
  return new B({
    message: typeof e.message == "string" ? e.message : void 0,
    error: typeof e.error == "string" ? e.error : void 0,
    kind: typeof e.kind == "string" ? e.kind : void 0,
    details: Y(e.details) ? e.details : void 0,
    retryable: typeof e.retryable == "boolean" ? e.retryable : void 0
  }, t, n);
}
function Oe(e, t) {
  if (e instanceof B) return e;
  if (Y(e) && Y(e.response) && Y(e.response.data)) {
    const { data: n, status: s } = e.response;
    return me(n, t, typeof s == "number" ? s : void 0);
  }
  return e instanceof Error ? e : new B({ kind: "UNAVAILABLE" }, t);
}
async function Ve(e, t) {
  let n;
  try {
    n = (await e()).data;
  } catch (s) {
    throw Oe(s, t);
  }
  if (n?.success === !0 && n.data !== void 0) return n.data;
  throw n?.success === !1 ? me(n, t) : new B({ kind: "INTERNAL", message: `${t}: invalid response envelope`, details: { code: "response_envelope_invalid" } }, t);
}
const ne = "/api/v1/work";
function se(e, t, n) {
  return Ve(() => Pe.post(e, t), n);
}
function ie(e, t, n, s) {
  return se(`${ne}/boards/${encodeURIComponent(e)}/${t}`, n, s);
}
function Ue(e) {
  return ie(e, "get_schema", {}, "Board schema");
}
async function ue(e, t, n) {
  const s = await ie(e, "query", t, n);
  if (s.reindexing || s.incomplete) throw new B({ details: { code: "work_read_incomplete" }, retryable: !0 }, n, 503);
  return { rows: s.items ?? [], after: s.after };
}
function Me(e, t, n) {
  return se(`${ne}/sprints/plan_close`, { board_id: e, sprint_id: t, rollover_id: n }, "Sprint closure preview");
}
function je(e) {
  return se(`${ne}/sprints/close`, e, "Sprint closure");
}
const Qe = 20, X = 10, fe = ["sprint", "milestone"];
function U(e) {
  const t = e.values.planning_name ?? e.values.title ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function ge(e, t, n) {
  return e.processes.find((c) => c.id === e.item_types.find((d) => d.id === t.type)?.process)?.states.find((c) => c.id === n);
}
function Ye(e, t) {
  const n = (s) => ge(e, t, s)?.name ?? s.replaceAll("_", " ");
  return typeof t.state == "string" ? n(t.state) : Object.values(t.state).map(n).join(", ");
}
function He(e, t) {
  const n = typeof t.state == "string" ? ge(e, t, t.state) : void 0;
  return n?.id === "blocked" ? "danger" : n?.category === "completed" || n?.category === "done" || n?.id === "done" ? "success" : n?.category === "started" ? "info" : "secondary";
}
function ye(e) {
  return e.fields.some((t) => t.code === "story_points" && ["int", "dec"].includes(t.form ?? ""));
}
function Je(e, t) {
  return {
    where: { and: [{ field: "type", op: "eq", value: "sprint" }, { field: "state", op: "eq", value: e }] },
    order: [{ field: "planning_start", dir: e === "closed" ? "desc" : "asc" }],
    limit: Qe,
    ...t === void 0 ? {} : { after: t }
  };
}
function Fe(e, t, n) {
  return {
    where: { and: [{ field: "type", op: "nin", value: fe }, t ? { field: "planning_sprint", op: "eq", value: { board: e, item: t } } : { field: "planning_sprint", op: "is_null", value: !0 }] },
    order: [{ field: "rank", dir: "asc" }],
    limit: X,
    ...n === void 0 ? {} : { after: n }
  };
}
function Ke(e, t) {
  return {
    where: { field: "type", op: "nin", value: fe },
    group_by: "planning_sprint",
    group_limit: 50,
    group_after: t,
    limit: 1,
    ...e ? { measures: [{ id: "points", op: "sum", field: "story_points" }] } : {}
  };
}
function Ze(e) {
  return Array.isArray(e?.snapshot.members) ? e.snapshot.members.length : 0;
}
function Ge(e) {
  const { planning_start: t, planning_end: n } = e.values;
  return typeof t == "string" && typeof n == "string" ? de(t) + " – " + de(n) : void 0;
}
function de(e) {
  const t = new Date(/^\d{4}-\d{2}-\d{2}$/.test(e) ? e + "T00:00:00" : e);
  return Number.isNaN(t.valueOf()) ? e : t.toLocaleDateString(void 0, { month: "short", day: "numeric" });
}
class Xe extends B {
  constructor(t) {
    super({ details: t ? { code: t } : void 0, retryable: !1 }, "Sprint closure", 200);
  }
}
function et(e) {
  const t = e.outcomes.find((n) => n.rolled_back || !["applied", "unchanged"].includes(n.status));
  if (t || !e.applied && !e.outcomes.length) {
    const n = e.outcomes.find((s) => s.findings?.length && !s.rolled_back) ?? t;
    throw new Xe(n?.findings?.[0]?.code ?? n?.status);
  }
  return e;
}
function be(e) {
  return e instanceof B ? e.status : void 0;
}
function he(e) {
  return [401, 403, 404].includes(be(e) ?? 0);
}
function tt(e) {
  return e instanceof B ? e.retryable ?? (e.status === void 0 || e.status >= 500) : !0;
}
const ce = {
  planning_snapshot_stale: "The board changed. Review a fresh preview before closing the sprint.",
  planning_sprint_inactive: "This sprint is no longer active.",
  planning_rollover_ineligible: "Choose a different planned or active sprint, or move the issues to Backlog.",
  planning_write_required: "You need permission to edit this board to close the sprint.",
  planning_close_denied: "Work refused the sprint closure. Check sprint and membership permissions.",
  planning_rollover_limit: "Move unfinished issues out of the sprint to reduce the total below 200, then preview again.",
  planning_visibility_limit: "Reduce the sprint membership and try previewing again.",
  work_read_incomplete: "Work is updating this board. Try again in a moment.",
  permission_denied: "You do not have permission to make this change.",
  version_conflict: "An issue changed while you were working. Review the latest version and try again."
};
function M(e) {
  const t = e instanceof B ? e.details?.code : void 0, n = typeof t == "string" && /^[a-zA-Z0-9_]+$/.test(t) ? t : void 0;
  if (n && Object.hasOwn(ce, n)) return { code: n, message: ce[n] };
  const s = be(e), c = s === 403 ? "You do not have access to do that." : s === 404 ? "That board or issue is no longer available." : e instanceof B ? "Work could not complete the request. Try again." : "Could not reach Work. Check your connection and try again.";
  return { code: n, message: c };
}
class nt {
  constructor(t, n = () => crypto.randomUUID()) {
    this.send = t, this.key = n;
  }
  pending;
  get uncertain() {
    return this.pending !== void 0;
  }
  async submit(t) {
    const n = this.pending ?? Object.freeze({ ...JSON.parse(JSON.stringify(t)), key: this.key() });
    this.pending = n;
    try {
      const s = await this.send(n);
      return this.pending = void 0, s;
    } catch (s) {
      throw tt(s) || (this.pending = void 0), s;
    }
  }
}
const st = {
  class: "planning-skeleton",
  role: "status"
}, it = { class: "planning-visually-hidden" }, ee = /* @__PURE__ */ Q({
  __name: "RowsSkeleton",
  props: {
    label: {},
    rows: { default: 5 }
  },
  setup(e) {
    return (t, n) => (o(), g("div", st, [
      k("span", it, C(e.label), 1),
      (o(!0), g(Z, null, G(e.rows, (s) => (o(), w(i(We), {
        key: s,
        animation: "none",
        height: "28px",
        "aria-hidden": "true"
      }))), 128))
    ]));
  }
});
function K(e, t, n) {
  const s = E([]), c = E(), d = E(), p = D(!1), m = D(!1), r = te();
  let _ = !1;
  function y() {
    r(), s.value = [], c.value = void 0, d.value = void 0, p.value = !1, m.value = !1;
  }
  async function b(v = !1) {
    const S = v ? c.value : void 0;
    if (v && (m.value || S === void 0)) return;
    const A = r();
    _ = v, m.value = !0, d.value = void 0;
    try {
      const $ = await e(S);
      if (!A()) return;
      const q = new Map((v ? s.value : []).map((I) => [t(I), I]));
      for (const I of $.rows) q.set(t(I), I);
      s.value = Array.from(q.values()), c.value = $.after, p.value = !0;
    } catch ($) {
      if (!A()) return;
      he($) && (s.value = [], c.value = void 0, p.value = !1, n?.($)), d.value = $;
    } finally {
      A() && (m.value = !1);
    }
  }
  return pe(y), { rows: s, after: c, error: d, pending: m, loaded: p, reset: y, load: b, retry: () => b(_) };
}
const at = ["id"], ot = { class: "planning-close" }, lt = { dir: "auto" }, rt = ["for"], ut = {
  key: 0,
  role: "status"
}, dt = {
  key: 1,
  class: "kx-notice",
  role: "status"
}, ct = {
  key: 2,
  class: "kx-notice error planning-failure",
  role: "alert"
}, pt = { key: 0 }, vt = /* @__PURE__ */ Q({
  __name: "SprintClose",
  props: {
    board: {},
    sprint: {},
    destinations: {},
    defaultDestination: {},
    canWrite: { type: Boolean }
  },
  emits: ["close", "changed"],
  setup(e, { emit: t }) {
    const n = e, s = t, c = Le(), d = D(n.defaultDestination), p = E(), m = D(!1), r = D(!1), _ = D(!1), y = E(), b = te(), v = new nt((h) => je(h).then(et)), S = T(() => [{ id: void 0, title: "Backlog" }, ...n.destinations.filter((h) => h.id !== n.sprint.id).map((h) => ({ id: h.id, title: U(h) }))]), A = T(() => S.value.find((h) => h.id === d.value)?.title ?? "Backlog"), $ = T(() => Ze(p.value)), q = T(() => M(y.value));
    async function I() {
      if (!n.canWrite || r.value || _.value) return;
      const h = b();
      p.value = void 0, y.value = void 0, m.value = !0;
      try {
        const x = await Me(n.board, n.sprint.id, d.value);
        h() && (p.value = x);
      } catch (x) {
        h() && (y.value = x);
      } finally {
        h() && (m.value = !1);
      }
    }
    async function z() {
      if (!n.canWrite || !p.value || r.value) return;
      r.value = !0, y.value = void 0;
      const { snapshot: h, token: x } = p.value;
      try {
        const R = await v.submit({ snapshot: h, token: x });
        s("changed", R.seq ?? R.as_of);
      } catch (R) {
        y.value = R, M(R).code === "planning_snapshot_stale" && (p.value = void 0);
      } finally {
        r.value = !1, _.value = v.uncertain;
      }
    }
    j(d, I, { immediate: !0 }), pe(b);
    function O(h) {
      !h && !r.value && !_.value && s("close");
    }
    return (h, x) => (o(), w(i(Te), {
      visible: "",
      modal: "",
      draggable: !1,
      closable: !r.value && !_.value,
      "close-on-escape": !r.value && !_.value,
      "aria-labelledby": i(c) + "-heading",
      style: { width: "min(28rem, calc(100% - 1.5rem))" },
      "onUpdate:visible": O
    }, {
      header: N(() => [
        k("span", {
          id: i(c) + "-heading",
          class: "kx-modal-head-title"
        }, "Close sprint", 8, at)
      ]),
      footer: N(() => [
        L(i(W), {
          label: "Cancel",
          severity: "secondary",
          outlined: "",
          disabled: r.value || _.value,
          onClick: x[1] || (x[1] = (R) => O(!1))
        }, null, 8, ["disabled"]),
        L(i(W), {
          label: _.value ? "Retry closure" : "Close sprint",
          disabled: !p.value || !e.canWrite,
          loading: r.value,
          onClick: z
        }, null, 8, ["label", "disabled", "loading"])
      ]),
      default: N(() => [
        k("div", ot, [
          k("p", null, [
            k("strong", lt, C(i(U)(e.sprint)), 1),
            x[2] || (x[2] = Re(" will close. Completed and canceled issues stay in this sprint.", -1))
          ]),
          k("label", {
            for: i(c) + "-destination"
          }, "Move unfinished issues to", 8, rt),
          L(i(De), {
            modelValue: d.value,
            "onUpdate:modelValue": x[0] || (x[0] = (R) => d.value = R),
            "input-id": i(c) + "-destination",
            options: S.value,
            "option-label": "title",
            "option-value": "id",
            disabled: r.value || _.value || !e.canWrite,
            fluid: ""
          }, null, 8, ["modelValue", "input-id", "options", "disabled"]),
          m.value ? (o(), g("p", ut, "Preparing preview…")) : f("", !0),
          p.value ? (o(), g("p", dt, C($.value) + " unfinished " + C($.value === 1 ? "issue" : "issues") + " will move to " + C(A.value) + ". ", 1)) : f("", !0),
          y.value ? (o(), g("div", ct, [
            k("span", null, C(q.value.message), 1),
            q.value.code ? (o(), g("small", pt, C(q.value.code), 1)) : f("", !0),
            !p.value && e.canWrite ? (o(), w(i(W), {
              key: 1,
              type: "button",
              text: "",
              size: "small",
              label: "Preview again",
              onClick: I
            })) : f("", !0)
          ])) : f("", !0)
        ])
      ]),
      _: 1
    }, 8, ["closable", "close-on-escape", "aria-labelledby"]));
  }
}), mt = ["aria-label", "title", "onClick"], ft = { class: "planning-issue-key" }, gt = {
  dir: "auto",
  class: "planning-issue-title"
}, yt = { class: "planning-issue-type" }, bt = { key: 0 }, ht = {
  key: 1,
  class: "planning-empty-value",
  "aria-label": "No estimate"
}, kt = /* @__PURE__ */ Q({
  __name: "SprintIssues",
  props: {
    rows: {},
    schema: {}
  },
  emits: ["open"],
  setup(e, { emit: t }) {
    const n = e, s = t, c = T(() => ye(n.schema));
    function d(p) {
      return n.schema.item_types.find((m) => m.id === p.type)?.title ?? p.type;
    }
    return (p, m) => (o(), w(i(Ee), {
      value: e.rows,
      "data-key": "id",
      size: "small",
      class: "planning-issues",
      pt: { table: { "aria-label": "Sprint issues" } }
    }, {
      default: N(() => [
        L(i(F), { header: "Issue" }, {
          body: N(({ data: r }) => [
            k("button", {
              type: "button",
              class: "planning-issue-link kx-focus-outline",
              "aria-label": r.key + " " + i(U)(r),
              title: i(U)(r),
              onClick: (_) => s("open", r.id)
            }, [
              k("span", ft, C(r.key), 1),
              k("span", gt, C(i(U)(r)), 1),
              k("small", yt, C(d(r)), 1)
            ], 8, mt)
          ]),
          _: 1
        }),
        L(i(F), {
          header: "Status",
          "header-class": "planning-issue-status",
          "body-class": "planning-issue-status"
        }, {
          body: N(({ data: r }) => [
            L(i(ve), {
              value: i(Ye)(e.schema, r),
              severity: i(He)(e.schema, r),
              class: "kx-tag-sm"
            }, null, 8, ["value", "severity"])
          ]),
          _: 1
        }),
        c.value ? (o(), w(i(F), {
          key: 0,
          header: "Points",
          "header-class": "planning-issue-points",
          "body-class": "planning-issue-points"
        }, {
          body: N(({ data: r }) => [
            typeof r.values.story_points == "number" ? (o(), g("span", bt, C(r.values.story_points), 1)) : (o(), g("span", ht, "—"))
          ]),
          _: 1
        })) : f("", !0)
      ]),
      _: 1
    }, 8, ["value"]));
  }
}), _t = {
  class: "planning-sprints",
  "aria-label": "Sprint planning"
}, wt = { class: "planning-sprint-summary" }, Ct = { class: "planning-sprint-name" }, $t = { dir: "auto" }, xt = { key: 0 }, St = {
  key: 1,
  class: "planning-sprint-total"
}, At = {
  key: 0,
  class: "planning-sprint-issues"
}, qt = {
  key: 1,
  class: "kx-notice error",
  role: "alert"
}, Lt = {
  key: 3,
  class: "kx-empty-sub"
}, Rt = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, Pt = {
  key: 2,
  class: "kx-notice error",
  role: "alert"
}, Wt = /* @__PURE__ */ Q({
  __name: "SprintsPanel",
  props: {
    board: {},
    canWrite: { type: Boolean },
    schema: {},
    sequence: {}
  },
  emits: ["open", "changed", "denied"],
  setup(e, { expose: t, emit: n }) {
    const s = e, c = n, d = D(), p = E(), m = (a) => c("denied", a), r = ["active", "planned", "closed"], _ = { active: "Active", planned: "Upcoming", closed: "Closed" }, y = { active: "success", planned: "info", closed: "secondary" }, b = () => s.sequence === void 0 ? {} : { min_seq: s.sequence };
    function v(a) {
      return K(
        (l) => ue(s.board, { ...Je(a, l), ...b() }, "Sprints"),
        (l) => l.id,
        m
      );
    }
    const S = v("active"), A = v("planned"), $ = v("closed"), q = { active: S, planned: A, closed: $ }, I = T(() => [...A.rows.value, ...S.rows.value]), z = K((a) => ue(s.board, {
      ...Fe(s.board, d.value === "backlog" ? void 0 : d.value, a),
      ...b()
    }, "Sprint issues"), (a) => a.id, m), { rows: O, after: h, error: x, pending: R, loaded: ae } = z, P = K(async (a) => {
      const l = await ie(s.board, "query", { ...Ke(ye(s.schema), a), ...b() }, "Sprint totals");
      return { rows: l.groups ?? [], after: l.group_after };
    }, (a) => a.value?.item ?? "backlog", m), ke = T(() => [S, A, $, P].some((a) => a.pending.value && !a.loaded.value)), oe = T(() => new Map(P.rows.value.map((a) => [a.value?.item ?? "backlog", a]))), _e = T(() => [
      ...S.rows.value.map((a) => H(a, "active")),
      ...A.rows.value.map((a) => H(a, "planned")),
      { id: "backlog", label: "Backlog" },
      ...$.rows.value.map((a) => H(a, "closed"))
    ]);
    function H(a, l) {
      return { id: a.id, sprint: a, state: l, label: U(a), dates: Ge(a) };
    }
    function we(a) {
      d.value = typeof a == "string" ? a : void 0;
    }
    function le(a) {
      const l = oe.value.get(a);
      if (!l && (!P.loaded.value || P.after.value || P.error.value)) return;
      const u = l?.count ?? 0;
      return u + (u === 1 ? " issue" : " issues") + (l?.measures?.points == null ? "" : " · " + l.measures.points + " pts");
    }
    function Ce(a) {
      const l = oe.value.get(a)?.count;
      return l === void 0 ? 5 : Math.max(1, Math.min(l, X) + +(l > X));
    }
    async function J() {
      const a = s.board, l = Promise.all([A.load(), $.load(), P.load()]);
      await S.load(), s.board === a && (d.value || (d.value = S.rows.value[0]?.id ?? "backlog"), await l);
    }
    function re() {
      return Promise.all([J(), d.value ? z.load() : void 0]);
    }
    t({ refresh: re });
    function $e(a) {
      p.value = void 0, c("changed", a), a === void 0 && re();
    }
    return j(() => s.board, () => {
      d.value = void 0, p.value = void 0;
      for (const a of [S, A, $, z, P]) a.reset();
      J();
    }, { immediate: !0 }), j(d, (a) => {
      z.reset(), a && z.load();
    }), j(() => s.sequence, () => {
      J(), d.value && z.load();
    }), (a, l) => (o(), g("section", _t, [
      ke.value ? (o(), w(ee, {
        key: 0,
        label: "Loading sprints…"
      })) : (o(), w(i(Ne), {
        key: 1,
        value: d.value,
        "onUpdate:value": we
      }, {
        default: N(() => [
          (o(!0), g(Z, null, G(_e.value, (u) => (o(), w(i(Be), {
            key: u.id,
            value: u.id,
            "data-sprint": u.id
          }, {
            default: N(() => [
              L(i(ze), null, {
                default: N(() => [
                  k("span", wt, [
                    k("span", Ct, [
                      k("strong", $t, C(u.label), 1),
                      u.dates ? (o(), g("small", xt, C(u.dates), 1)) : f("", !0)
                    ]),
                    u.state ? (o(), w(i(ve), {
                      key: 0,
                      value: _[u.state],
                      severity: y[u.state],
                      class: "kx-tag-sm"
                    }, null, 8, ["value", "severity"])) : f("", !0),
                    le(u.id) ? (o(), g("small", St, C(le(u.id)), 1)) : f("", !0)
                  ])
                ]),
                _: 2
              }, 1024),
              L(i(Ie), null, {
                default: N(() => [
                  d.value === u.id ? (o(), g("div", At, [
                    u.state === "active" && u.sprint && e.canWrite ? (o(), w(i(W), {
                      key: 0,
                      class: "planning-sprint-close",
                      label: "Close sprint",
                      severity: "secondary",
                      outlined: "",
                      size: "small",
                      onClick: (V) => p.value = u.sprint
                    }, null, 8, ["onClick"])) : f("", !0),
                    i(x) ? (o(), g("div", qt, [
                      k("span", null, C(i(M)(i(x)).message), 1),
                      L(i(W), {
                        text: "",
                        type: "button",
                        size: "small",
                        label: "Retry issues",
                        onClick: l[0] || (l[0] = (V) => i(z).retry())
                      })
                    ])) : i(R) && !i(ae) ? (o(), w(ee, {
                      key: 2,
                      label: "Loading sprint issues…",
                      rows: Ce(u.id)
                    }, null, 8, ["rows"])) : i(ae) && !i(O).length ? (o(), g("p", Lt, "No issues in this " + C(u.sprint ? "sprint" : "backlog") + ".", 1)) : f("", !0),
                    i(O).length ? (o(), w(kt, {
                      key: 4,
                      rows: i(O),
                      schema: e.schema,
                      onOpen: l[1] || (l[1] = (V) => c("open", V))
                    }, null, 8, ["rows", "schema"])) : f("", !0),
                    i(h) ? (o(), w(i(W), {
                      key: 5,
                      type: "button",
                      severity: "secondary",
                      outlined: "",
                      size: "small",
                      label: "Load more issues",
                      loading: i(R),
                      onClick: l[2] || (l[2] = (V) => i(z).load(!0))
                    }, null, 8, ["loading"])) : f("", !0)
                  ])) : f("", !0)
                ]),
                _: 2
              }, 1024)
            ]),
            _: 2
          }, 1032, ["value", "data-sprint"]))), 128))
        ]),
        _: 1
      }, 8, ["value"])),
      (o(), g(Z, null, G(r, (u) => k("div", { key: u }, [
        q[u].error.value ? (o(), g("div", Rt, [
          k("span", null, C(i(M)(q[u].error.value).message), 1),
          L(i(W), {
            type: "button",
            label: "Retry sprints",
            size: "small",
            text: "",
            onClick: (V) => q[u].retry()
          }, null, 8, ["onClick"])
        ])) : f("", !0),
        q[u].after.value ? (o(), w(i(W), {
          key: 1,
          label: "Load more " + _[u].toLowerCase() + " sprints",
          type: "button",
          text: "",
          size: "small",
          onClick: (V) => q[u].load(!0)
        }, null, 8, ["label", "onClick"])) : f("", !0)
      ])), 64)),
      i(P).error.value ? (o(), g("div", Pt, [
        l[6] || (l[6] = k("span", null, "Could not load sprint totals.", -1)),
        L(i(W), {
          type: "button",
          label: "Retry totals",
          size: "small",
          text: "",
          onClick: l[3] || (l[3] = (u) => i(P).retry())
        })
      ])) : f("", !0),
      i(P).after.value ? (o(), w(i(W), {
        key: 3,
        type: "button",
        label: "Load more totals",
        text: "",
        size: "small",
        onClick: l[4] || (l[4] = (u) => i(P).load(!0))
      })) : f("", !0),
      p.value ? (o(), w(vt, {
        key: 4,
        board: e.board,
        sprint: p.value,
        destinations: I.value,
        "default-destination": i(A).rows.value[0]?.id,
        "can-write": e.canWrite,
        onClose: l[5] || (l[5] = (u) => p.value = void 0),
        onChanged: $e
      }, null, 8, ["board", "sprint", "destinations", "default-destination", "can-write"])) : f("", !0)
    ]));
  }
}), Nt = { class: "planning-panel" }, It = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, zt = /* @__PURE__ */ Q({
  __name: "SprintsRoot",
  setup(e) {
    const t = xe(), n = Se(), s = E(), c = E(), d = D(), p = te();
    async function m() {
      const y = t.value.boardId, b = p();
      if (c.value = void 0, !y) {
        s.value = void 0;
        return;
      }
      try {
        const v = await Ue(y);
        b() && (s.value = v.compiled);
      } catch (v) {
        if (!b()) return;
        c.value = v, he(v) && r(v);
      }
    }
    function r(y) {
      n("error", { message: M(y).message });
    }
    let _ = !1;
    return Ae(async () => {
      await m(), _ && await d.value?.refresh(), _ = !0;
    }), j(() => t.value.boardId, (y, b) => {
      y !== b && (s.value = void 0, m());
    }), (y, b) => (o(), g("div", Nt, [
      c.value ? (o(), g("div", It, [
        k("span", null, C(i(M)(c.value).message), 1),
        L(i(W), {
          type: "button",
          label: "Retry",
          size: "small",
          text: "",
          onClick: m
        })
      ])) : !s.value && i(t).boardId ? (o(), w(ee, {
        key: 1,
        label: "Loading sprints…"
      })) : s.value && i(t).boardId ? (o(), w(Wt, {
        key: 2,
        ref_key: "panel",
        ref: d,
        board: i(t).boardId,
        "can-write": i(t).canWrite === !0,
        schema: s.value,
        sequence: i(t).sequence,
        onOpen: b[0] || (b[0] = (v) => i(n)("issue-open", { itemId: v })),
        onChanged: b[1] || (b[1] = (v) => i(n)("board-changed", { seq: v })),
        onDenied: r
      }, null, 8, ["board", "can-write", "schema", "sequence"])) : f("", !0)
    ]));
  }
}), Kt = { rootComponent: zt, plugins: [qe] };
export {
  Kt as config
};
