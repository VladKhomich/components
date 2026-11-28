import { defineComponent as ie, useId as ve, ref as V, shallowRef as J, computed as S, watch as U, onScopeDispose as me, openBlock as o, createBlock as b, unref as t, withCtx as B, createElementVNode as z, toDisplayString as g, createTextVNode as T, createVNode as W, createElementBlock as v, createCommentVNode as d, Fragment as te, renderList as ne } from "vue";
import be from "primevue/accordion";
import fe from "primevue/accordioncontent";
import ge from "primevue/accordionheader";
import ye from "primevue/accordionpanel";
import q from "primevue/button";
import ke from "primevue/tag";
import { J as se, M as he, t as Q, b as F, F as _e, K as we, m as Ce, c as xe, u as j, z as ae, i as H, q as oe } from "./kanban-page-Bu_2lEdM.js";
import { _ as $e } from "./IssueResults.vue_vue_type_script_setup_true_lang-BduKd3Hm.js";
import qe from "primevue/dialog";
import Pe from "primevue/select";
import { api as Le } from "@wippy-fe/proxy";
async function le(r, h) {
  const u = "/api/v1/work/sprints/" + r;
  let a;
  try {
    a = await Le.post(u, h);
  } catch (_) {
    const y = _.response;
    throw new se(y?.data, y?.status);
  }
  if (!a.data?.success || !a.data.data) throw new se(a.data, a.status);
  return a.data.data;
}
function Se(r, h, u) {
  return le("plan_close", { board_id: r, sprint_id: h, rollover_id: u });
}
function ze(r) {
  return le("close", r).then(he);
}
const Ne = ["id"], Re = { class: "kanban-sprint-preview" }, We = { dir: "auto" }, Be = ["for"], Ae = {
  key: 0,
  role: "status"
}, De = {
  key: 1,
  class: "kx-notice",
  role: "status"
}, Me = {
  key: 2,
  class: "kx-notice error",
  role: "alert"
}, Ve = { key: 0 }, Te = /* @__PURE__ */ ie({
  __name: "SprintClose",
  props: {
    board: {},
    sprint: {},
    destinations: {},
    defaultDestination: {},
    canWrite: { type: Boolean }
  },
  emits: ["close", "changed", "denied"],
  setup(r, { emit: h }) {
    const u = r, a = h, _ = ve(), y = V(u.defaultDestination), l = J(), w = V(!1), c = V(!1), C = V(!1), N = J(), M = _e(), E = new we(ze), A = S(() => [{ id: void 0, title: "Backlog" }, ...u.destinations.filter((i) => i.id !== u.sprint.id).map((i) => ({ id: i.id, title: Q(i) }))]), P = S(() => A.value.find((i) => i.id === y.value)?.title ?? "Backlog"), x = S(() => Array.isArray(l.value?.snapshot.members) ? l.value.snapshot.members.length : 0), R = {
      planning_snapshot_stale: "The board changed. Review a fresh preview before closing the sprint.",
      planning_sprint_inactive: "This sprint is no longer active.",
      planning_rollover_ineligible: "Choose a different planned or active sprint, or move the issues to Backlog.",
      planning_write_required: "You need permission to edit this board to close the sprint.",
      planning_close_denied: "Work refused the sprint closure. Check sprint and membership permissions.",
      planning_rollover_limit: "Move unfinished issues out of the sprint to reduce the total below 200, then preview again.",
      planning_visibility_limit: "Reduce the sprint membership and try previewing again."
    }, L = S(() => {
      const i = F(N.value);
      return { ...i, message: i.code && Object.hasOwn(R, i.code) ? R[i.code] : i.message };
    });
    async function O() {
      if (!u.canWrite || c.value || C.value) return;
      const i = M();
      l.value = void 0, N.value = void 0, w.value = !0;
      try {
        const p = await Se(u.board, u.sprint.id, y.value);
        i() && (l.value = p);
      } catch (p) {
        i() && (N.value = p);
      } finally {
        i() && (w.value = !1);
      }
    }
    async function $() {
      if (!u.canWrite || !l.value || c.value) return;
      c.value = !0, N.value = void 0;
      const { snapshot: i, token: p } = l.value;
      try {
        const m = await E.submit({ snapshot: i, token: p });
        a("changed", m.seq ?? m.as_of);
      } catch (m) {
        N.value = m, F(m).code === "planning_snapshot_stale" && (l.value = void 0), Ce(m) && a("denied", m);
      } finally {
        c.value = !1, C.value = E.uncertain;
      }
    }
    U(y, O, { immediate: !0 }), me(M);
    function D(i) {
      !i && !c.value && !C.value && a("close");
    }
    return (i, p) => (o(), b(t(qe), {
      visible: "",
      modal: "",
      draggable: !1,
      closable: !c.value && !C.value,
      "close-on-escape": !c.value && !C.value,
      "aria-labelledby": t(_) + "-heading",
      style: { width: "min(28rem, calc(100% - 1.5rem))" },
      "onUpdate:visible": D
    }, {
      header: B(() => [
        z("span", {
          id: t(_) + "-heading",
          class: "kx-modal-head-title"
        }, "Close sprint", 8, Ne)
      ]),
      footer: B(() => [
        W(t(q), {
          label: "Cancel",
          severity: "secondary",
          outlined: "",
          disabled: c.value || C.value,
          onClick: p[1] || (p[1] = (m) => D(!1))
        }, null, 8, ["disabled"]),
        W(t(q), {
          label: C.value ? "Retry closure" : "Close sprint",
          disabled: !l.value || !r.canWrite,
          loading: c.value,
          onClick: $
        }, null, 8, ["label", "disabled", "loading"])
      ]),
      default: B(() => [
        z("div", Re, [
          z("p", null, [
            z("strong", We, g(t(Q)(r.sprint)), 1),
            p[2] || (p[2] = T(" will close. Completed and canceled issues stay in this sprint.", -1))
          ]),
          z("label", {
            for: t(_) + "-destination"
          }, "Move unfinished issues to", 8, Be),
          W(t(Pe), {
            modelValue: y.value,
            "onUpdate:modelValue": p[0] || (p[0] = (m) => y.value = m),
            "input-id": t(_) + "-destination",
            "aria-label": "Move unfinished issues to",
            options: A.value,
            "option-label": "title",
            "option-value": "id",
            disabled: c.value || C.value || !r.canWrite,
            fluid: ""
          }, null, 8, ["modelValue", "input-id", "options", "disabled"]),
          w.value ? (o(), v("p", Ae, "Preparing preview…")) : d("", !0),
          l.value ? (o(), v("p", De, g(x.value) + " unfinished " + g(x.value === 1 ? "issue" : "issues") + " will move to " + g(P.value) + ". ", 1)) : d("", !0),
          N.value ? (o(), v("div", Me, [
            T(g(L.value.message) + " ", 1),
            L.value.code ? (o(), v("small", Ve, g(L.value.code), 1)) : d("", !0),
            !l.value && r.canWrite ? (o(), b(t(q), {
              key: 1,
              type: "button",
              text: "",
              size: "small",
              label: "Preview again",
              onClick: O
            })) : d("", !0)
          ])) : d("", !0)
        ])
      ]),
      _: 1
    }, 8, ["closable", "close-on-escape", "aria-labelledby"]));
  }
}), Ee = 10;
function Oe(r, h, u) {
  return {
    where: { and: [{ field: "type", op: "nin", value: ["sprint", "milestone"] }, h ? { field: "planning_sprint", op: "eq", value: { board: r, item: h } } : { field: "planning_sprint", op: "is_null", value: !0 }] },
    order: [{ field: "rank", dir: "asc" }],
    limit: Ee,
    ...u === void 0 ? {} : { after: u }
  };
}
const Ue = {
  class: "kanban-sprints",
  "aria-label": "Sprint planning"
}, Fe = { class: "kanban-sprint-summary" }, Ie = { class: "kanban-sprint-name" }, Ke = { dir: "auto" }, je = { key: 0 }, He = {
  key: 1,
  class: "kanban-sprint-total"
}, Je = {
  key: 0,
  class: "kanban-sprint-issues"
}, Qe = {
  key: 1,
  class: "kx-notice error",
  role: "alert"
}, Ye = {
  key: 3,
  class: "kx-empty-sub"
}, Ge = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, Xe = {
  key: 2,
  class: "kx-notice error",
  role: "alert"
}, ct = /* @__PURE__ */ ie({
  __name: "SprintsPanel",
  props: {
    work: {},
    board: {},
    schema: {},
    sequence: {}
  },
  emits: ["open", "changed", "denied"],
  setup(r, { expose: h, emit: u }) {
    const a = r, _ = u, y = S(() => xe(a.schema)), l = V(), w = J(), c = (e) => _("denied", e), C = { field: "type", op: "eq", value: "sprint" }, N = ["active", "planned", "closed"], M = { active: "Active", planned: "Upcoming", closed: "Closed" }, E = { active: "success", planned: "info", closed: "secondary" };
    function A(e) {
      return j((s) => oe(a.work, a.board.board_id, {
        where: { and: [C, { field: "state", op: "eq", value: e }] },
        order: [{ field: "planning_start", dir: e === "closed" ? "desc" : "asc" }],
        limit: H,
        after: s,
        min_seq: a.sequence
      }), (s) => s.id, c);
    }
    const P = A("active"), x = A("planned"), R = A("closed"), L = { active: P, planned: x, closed: R }, O = S(() => [...x.rows.value, ...P.rows.value]), $ = j((e) => oe(a.work, a.board.board_id, {
      ...Oe(a.board.board_id, l.value === "backlog" ? void 0 : l.value, e),
      min_seq: a.sequence
    }), (e) => e.id, c), { rows: D, after: i, error: p, pending: m, loaded: Y } = $, k = j(async (e) => {
      const s = {
        where: { field: "type", op: "nin", value: ["sprint", "milestone"] },
        group_by: "planning_sprint",
        group_limit: 50,
        group_after: e,
        limit: 1,
        min_seq: a.sequence,
        measures: y.value.fields.some((f) => f.code === "story_points" && ["int", "dec"].includes(f.form ?? "")) ? [{ id: "points", op: "sum", field: "story_points" }] : void 0
      }, n = await a.work.boardRead(
        a.board.board_id,
        "query",
        s
      );
      return { rows: n.groups ?? [], after: n.group_after };
    }, (e) => e.value?.item ?? "backlog", c), re = S(() => [P, x, R, k].some((e) => e.pending.value && !e.loaded.value)), G = S(() => new Map(k.rows.value.map((e) => [e.value?.item ?? "backlog", e]))), de = S(() => [
      ...P.rows.value.map((e) => I(e, "active")),
      ...x.rows.value.map((e) => I(e, "planned")),
      { id: "backlog", label: "Backlog" },
      ...R.rows.value.map((e) => I(e, "closed"))
    ]);
    function I(e, s) {
      const { planning_start: n, planning_end: f } = e.values;
      return { id: e.id, sprint: e, state: s, label: Q(e), dates: typeof n == "string" && typeof f == "string" ? X(n) + " – " + X(f) : void 0 };
    }
    function X(e) {
      const s = new Date(/^\d{4}-\d{2}-\d{2}$/.test(e) ? e + "T00:00:00" : e);
      return Number.isNaN(s.valueOf()) ? e : s.toLocaleDateString(void 0, { month: "short", day: "numeric" });
    }
    function ue(e) {
      l.value = typeof e == "string" ? e : void 0;
    }
    function Z(e) {
      const s = G.value.get(e);
      if (!s && (!k.loaded.value || k.after.value || k.error.value)) return;
      const n = s?.count ?? 0;
      return n + (n === 1 ? " issue" : " issues") + (s?.measures?.points == null ? "" : " · " + s.measures.points + " pts");
    }
    function ce(e) {
      const s = G.value.get(e)?.count;
      return s === void 0 ? 5 : Math.max(1, Math.min(s, H) + +(s > H));
    }
    async function K() {
      const e = a.board.board_id, s = Promise.all([x.load(), R.load(), k.load()]);
      await P.load(), a.board.board_id === e && (l.value || (l.value = P.rows.value[0]?.id ?? "backlog"), await s);
    }
    function ee() {
      return Promise.all([K(), l.value ? $.load() : void 0]);
    }
    h({ refresh: ee });
    function pe(e) {
      w.value = void 0, _("changed", e), e === void 0 && ee();
    }
    return U(() => a.board.board_id, () => {
      l.value = void 0, w.value = void 0;
      for (const e of [P, x, R, $, k]) e.reset();
      K();
    }, { immediate: !0 }), U(l, (e) => {
      $.reset(), e && $.load();
    }), U(() => a.sequence, () => {
      K(), l.value && $.load();
    }), (e, s) => (o(), v("section", Ue, [
      re.value ? (o(), b(ae, {
        key: 0,
        variant: "rows",
        label: "Loading sprints…"
      })) : (o(), b(t(be), {
        key: 1,
        value: l.value,
        "onUpdate:value": ue
      }, {
        default: B(() => [
          (o(!0), v(te, null, ne(de.value, (n) => (o(), b(t(ye), {
            key: n.id,
            value: n.id,
            "data-sprint": n.id
          }, {
            default: B(() => [
              W(t(ge), null, {
                default: B(() => [
                  z("span", Fe, [
                    z("span", Ie, [
                      z("strong", Ke, g(n.label), 1),
                      n.dates ? (o(), v("small", je, g(n.dates), 1)) : d("", !0)
                    ]),
                    n.state ? (o(), b(t(ke), {
                      key: 0,
                      value: M[n.state],
                      severity: E[n.state],
                      class: "kx-tag-sm"
                    }, null, 8, ["value", "severity"])) : d("", !0),
                    Z(n.id) ? (o(), v("small", He, g(Z(n.id)), 1)) : d("", !0)
                  ])
                ]),
                _: 2
              }, 1024),
              W(t(fe), null, {
                default: B(() => [
                  l.value === n.id ? (o(), v("div", Je, [
                    n.state === "active" && n.sprint && r.board.access.write ? (o(), b(t(q), {
                      key: 0,
                      class: "kanban-sprint-close",
                      label: "Close sprint",
                      severity: "secondary",
                      outlined: "",
                      size: "small",
                      onClick: (f) => w.value = n.sprint
                    }, null, 8, ["onClick"])) : d("", !0),
                    t(p) ? (o(), v("div", Qe, [
                      T(g(t(F)(t(p)).message) + " ", 1),
                      W(t(q), {
                        text: "",
                        type: "button",
                        size: "small",
                        label: "Retry issues",
                        onClick: s[0] || (s[0] = (f) => t($).retry())
                      })
                    ])) : t(m) && !t(Y) ? (o(), b(ae, {
                      key: 2,
                      variant: "rows",
                      label: "Loading sprint issues…",
                      rows: ce(n.id)
                    }, null, 8, ["rows"])) : t(Y) && !t(D).length ? (o(), v("p", Ye, "No issues in this " + g(n.sprint ? "sprint" : "backlog") + ".", 1)) : d("", !0),
                    t(D).length ? (o(), b($e, {
                      key: 4,
                      rows: t(D),
                      schema: y.value,
                      details: "planning",
                      label: "Sprint issues",
                      onOpen: s[1] || (s[1] = (f) => _("open", f))
                    }, null, 8, ["rows", "schema"])) : d("", !0),
                    t(i) ? (o(), b(t(q), {
                      key: 5,
                      type: "button",
                      severity: "secondary",
                      outlined: "",
                      size: "small",
                      label: "Load more issues",
                      loading: t(m),
                      onClick: s[2] || (s[2] = (f) => t($).load(!0))
                    }, null, 8, ["loading"])) : d("", !0)
                  ])) : d("", !0)
                ]),
                _: 2
              }, 1024)
            ]),
            _: 2
          }, 1032, ["value", "data-sprint"]))), 128))
        ]),
        _: 1
      }, 8, ["value"])),
      (o(), v(te, null, ne(N, (n) => z("div", { key: n }, [
        L[n].error.value ? (o(), v("div", Ge, [
          T(g(t(F)(L[n].error.value).message) + " ", 1),
          W(t(q), {
            type: "button",
            label: "Retry sprints",
            size: "small",
            text: "",
            onClick: (f) => L[n].retry()
          }, null, 8, ["onClick"])
        ])) : d("", !0),
        L[n].after.value ? (o(), b(t(q), {
          key: 1,
          label: "Load more " + M[n].toLowerCase() + " sprints",
          type: "button",
          text: "",
          size: "small",
          onClick: (f) => L[n].load(!0)
        }, null, 8, ["label", "onClick"])) : d("", !0)
      ])), 64)),
      t(k).error.value ? (o(), v("div", Xe, [
        s[6] || (s[6] = T(" Could not load sprint totals. ", -1)),
        W(t(q), {
          type: "button",
          label: "Retry totals",
          size: "small",
          text: "",
          onClick: s[3] || (s[3] = (n) => t(k).retry())
        })
      ])) : d("", !0),
      t(k).after.value ? (o(), b(t(q), {
        key: 3,
        type: "button",
        label: "Load more totals",
        text: "",
        size: "small",
        onClick: s[4] || (s[4] = (n) => t(k).load(!0))
      })) : d("", !0),
      w.value ? (o(), b(Te, {
        key: 4,
        board: r.board.board_id,
        sprint: w.value,
        destinations: O.value,
        "default-destination": t(x).rows.value[0]?.id,
        "can-write": r.board.access.write,
        onClose: s[5] || (s[5] = (n) => w.value = void 0),
        onChanged: pe,
        onDenied: c
      }, null, 8, ["board", "sprint", "destinations", "default-destination", "can-write"])) : d("", !0)
    ]));
  }
});
export {
  ct as default
};
