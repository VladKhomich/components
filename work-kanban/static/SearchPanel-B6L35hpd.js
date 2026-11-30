import { defineComponent as j, computed as B, openBlock as r, createBlock as y, unref as e, withCtx as x, createVNode as p, createElementVNode as h, toDisplayString as q, createElementBlock as v, useId as Q, ref as A, watch as R, createCommentVNode as k, withModifiers as X, createTextVNode as Y } from "vue";
import { e as Z, w as ee, t as I, s as se, I as ae, d as L, g as te, y as oe, i as re, H as ie, c as ne, u as D, x as le, J as ce, A as ue, L as de } from "./kanban-page-BfDxqFKJ.js";
import N from "primevue/button";
import me from "primevue/inputtext";
import be from "primevue/select";
import V from "primevue/column";
import pe from "primevue/datatable";
import { _ as he } from "./IssueStatus.vue_vue_type_script_setup_true_lang-DGHjBxZ-.js";
const ve = { class: "kanban-backlog-issue" }, ye = ["aria-label", "title", "onClick"], _e = { class: "kanban-backlog-key" }, fe = {
  dir: "auto",
  class: "kanban-backlog-summary"
}, ke = {
  key: 1,
  class: "kanban-empty-value"
}, we = {
  key: 1,
  class: "kanban-empty-value"
}, ge = /* @__PURE__ */ j({
  __name: "IssueResults",
  props: {
    rows: {},
    schema: {},
    label: {}
  },
  emits: ["open"],
  setup(u, { emit: l }) {
    const i = u, a = l, _ = B(() => i.schema.fields.find((n) => n.code === "priority")?.options ?? []), w = Z(() => i.rows.map((n) => L(n.values.assignee)));
    function m(n) {
      return _.value.find((b) => b.id === n.values.priority)?.label;
    }
    function d(n) {
      return i.schema.item_types.find((b) => b.id === n.type)?.title;
    }
    function g(n) {
      const b = i.schema.processes.find((s) => s.id === i.schema.item_types.find(($) => $.id === n.type)?.process);
      return oe(b?.states.find((s) => s.id === n.state));
    }
    return (n, b) => (r(), y(e(pe), {
      value: u.rows,
      "data-key": "id",
      size: "small",
      class: "kanban-issue-results",
      pt: { table: { "aria-label": u.label } }
    }, {
      default: x(() => [
        p(e(V), { header: "Issue" }, {
          body: x(({ data: s }) => [
            h("div", ve, [
              p(ee, {
                type: s.type,
                label: d(s)
              }, null, 8, ["type", "label"]),
              h("button", {
                type: "button",
                class: "kanban-backlog-title kanban-result-link kx-focus-outline",
                "aria-label": s.key + " " + e(I)(s),
                title: e(I)(s),
                onClick: ($) => a("open", s.id)
              }, [
                h("span", _e, q(s.key), 1),
                h("span", fe, q(e(I)(s)), 1)
              ], 8, ye)
            ])
          ]),
          _: 1
        }),
        p(e(V), {
          header: "Status",
          "header-class": "kanban-result-status",
          "body-class": "kanban-result-status"
        }, {
          body: x(({ data: s }) => [
            p(he, {
              label: e(se)(u.schema, s),
              tone: g(s)
            }, null, 8, ["label", "tone"])
          ]),
          _: 1
        }),
        p(e(V), {
          header: "Priority",
          "header-class": "kanban-result-extra",
          "body-class": "kanban-result-extra"
        }, {
          body: x(({ data: s }) => [
            typeof s.values.priority == "string" ? (r(), y(ae, {
              key: 0,
              priority: s.values.priority,
              label: m(s),
              text: ""
            }, null, 8, ["priority", "label"])) : (r(), v("span", ke, "—"))
          ]),
          _: 1
        }),
        p(e(V), {
          header: "Assignee",
          "header-class": "kanban-result-extra",
          "body-class": "kanban-result-extra"
        }, {
          body: x(({ data: s }) => [
            e(L)(s.values.assignee) ? (r(), y(te, {
              key: 0,
              id: e(L)(s.values.assignee).id,
              name: e(w)(s.values.assignee) ?? "Person unavailable",
              text: ""
            }, null, 8, ["id", "name"])) : (r(), v("span", we, "—"))
          ]),
          _: 1
        })
      ]),
      _: 1
    }, 8, ["value", "pt"]));
  }
});
function U(u, l, i) {
  const a = u.trim(), _ = { limit: re, ...i === void 0 ? {} : { after: i } };
  if (l) return { view: l, body: _ };
  if (a) return { body: { ..._, where: { match: a } } };
}
function z(u) {
  const l = ie(u), i = {
    search_indexing: "Search is indexing this board. Try again when the index is ready.",
    search_unavailable: "Search is unavailable on this board.",
    search_candidates_limit: "Refine your search to narrow the number of matching issues.",
    stale_view: "This saved view changed. Select it again to refresh the results."
  }, a = l.code && Object.hasOwn(i, l.code) ? i[l.code] : l.message;
  return { ...l, message: a };
}
const xe = {
  class: "kanban-search",
  "aria-label": "Work issue search"
}, $e = { class: "kanban-search-controls" }, Se = ["for"], Ce = ["for"], Ve = {
  key: 0,
  role: "alert"
}, qe = ["aria-busy"], Pe = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, Te = { key: 0 }, Re = {
  key: 2,
  class: "kx-notice",
  role: "status"
}, De = /* @__PURE__ */ j({
  __name: "SearchPanel",
  props: {
    work: {},
    board: {},
    schema: {},
    sequence: {}
  },
  emits: ["open", "denied"],
  setup(u, { expose: l, emit: i }) {
    const a = u, _ = i, w = Q(), m = A(""), d = A(), g = B(() => U(m.value, d.value)), n = B(() => ne(a.schema)), b = (o) => _("denied", o), s = D(async (o) => {
      const t = await a.work.boardRead(a.board.board_id, "list_views", { limit: 20, after: o });
      return { rows: ue(t.views).filter((c) => c.view && ["kanban_list", "kanban_table"].includes(c.view.type)), after: t.after };
    }, (o) => o.view_id, b), { rows: $, error: S, after: F, pending: H } = s, f = D(async (o) => {
      const t = U(m.value, d.value, o);
      if (!t) return { rows: [] };
      const c = { ...t.body, min_seq: a.sequence }, T = t.view ? await a.work.runView(t.view, c) : await a.work.boardRead(a.board.board_id, "query", c);
      return de(T, !0);
    }, (o) => o.id, b), { rows: P, after: J, error: C, loaded: E, pending: O, incomplete: K } = f;
    function M(o) {
      m.value = o ?? "", d.value = void 0;
    }
    function W(o) {
      d.value = o, o && (m.value = "");
    }
    function G() {
      return Promise.all([s.load(), g.value ? f.load() : void 0]);
    }
    return l({ refresh: G }), R(() => a.board.board_id, () => {
      m.value = "", d.value = void 0, s.reset(), s.load();
    }, { immediate: !0 }), R([() => m.value.trim(), d, () => a.board.board_id], (o, t, c) => {
      if (f.reset(), !g.value) return;
      const T = setTimeout(f.load, d.value ? 0 : 220);
      c(() => clearTimeout(T));
    }), R(() => a.sequence, () => {
      g.value && E.value && f.load();
    }), (o, t) => (r(), v("section", xe, [
      h("div", $e, [
        h("div", null, [
          h("label", {
            for: e(w) + "-query"
          }, "Search issues", 8, Se),
          p(e(me), {
            id: e(w) + "-query",
            type: "search",
            "model-value": m.value,
            placeholder: "Key, title, or description",
            fluid: "",
            "onUpdate:modelValue": M
          }, null, 8, ["id", "model-value"])
        ]),
        h("div", null, [
          h("label", {
            for: e(w) + "-views"
          }, "Saved search", 8, Ce),
          p(e(be), {
            "input-id": e(w) + "-views",
            "aria-label": "Saved search",
            "model-value": d.value,
            options: e($),
            "option-label": "title",
            "option-value": "view_id",
            "aria-busy": e(H),
            placeholder: "Choose a saved search",
            "show-clear": "",
            fluid: "",
            "onUpdate:modelValue": W
          }, {
            footer: x(() => [
              e(S) ? (r(), v("span", Ve, "Could not load saved searches.")) : k("", !0),
              e(F) || e(S) ? (r(), y(e(N), {
                key: 1,
                type: "button",
                text: "",
                size: "small",
                label: e(S) ? "Retry" : "Load more saved searches",
                onClick: t[0] || (t[0] = X((c) => e(S) ? e(s).retry() : e(s).load(!0), ["stop"]))
              }, null, 8, ["label"])) : k("", !0)
            ]),
            _: 1
          }, 8, ["input-id", "model-value", "options", "aria-busy"])
        ])
      ]),
      g.value ? (r(), v("div", {
        key: 0,
        class: "kanban-search-results",
        "aria-busy": e(O)
      }, [
        e(C) ? (r(), v("div", Pe, [
          Y(q(e(z)(e(C)).message) + " ", 1),
          e(z)(e(C)).code ? (r(), v("small", Te, q(e(z)(e(C)).code), 1)) : k("", !0),
          p(e(N), {
            type: "button",
            label: "Retry search",
            text: "",
            size: "small",
            onClick: t[1] || (t[1] = (c) => e(f).retry())
          })
        ])) : e(E) ? e(K) ? (r(), v("p", Re, "Search returned partial results. Try a narrower search.")) : e(P).length ? k("", !0) : (r(), y(ce, {
          key: 3,
          icon: "tabler:search",
          title: "No matching issues.",
          role: "status"
        })) : (r(), y(le, {
          key: 1,
          variant: "rows",
          label: "Searching issues…"
        })),
        e(P).length ? (r(), y(ge, {
          key: 4,
          rows: e(P),
          schema: n.value,
          label: "Search results",
          onOpen: t[2] || (t[2] = (c) => _("open", c))
        }, null, 8, ["rows", "schema"])) : k("", !0),
        e(J) ? (r(), y(e(N), {
          key: 5,
          type: "button",
          severity: "secondary",
          outlined: "",
          size: "small",
          label: "Load more",
          loading: e(O),
          onClick: t[3] || (t[3] = (c) => e(f).load(!0))
        }, null, 8, ["loading"])) : k("", !0)
      ], 8, qe)) : k("", !0)
    ]));
  }
});
export {
  De as default
};
