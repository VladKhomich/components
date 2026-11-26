import { defineComponent as M, useId as W, ref as N, computed as P, watch as x, openBlock as i, createElementBlock as b, createElementVNode as p, unref as e, createVNode as S, withCtx as A, createCommentVNode as u, createBlock as f, withModifiers as G, createTextVNode as H, toDisplayString as $ } from "vue";
import { i as J, L as Q, c as X, u as z, z as Y, N as Z, C as ee, O as ae, q as se } from "./kanban-page-C3HZZs1E.js";
import V from "primevue/button";
import te from "primevue/inputtext";
import oe from "primevue/select";
import { _ as re } from "./IssueResults.vue_vue_type_script_setup_true_lang-Bo_ozNHV.js";
function B(v, r, l) {
  const t = v.trim(), h = { limit: J, ...l === void 0 ? {} : { after: l } };
  if (r) return { view: r, body: h };
  if (t) return { body: { ...h, where: { match: t } } };
}
function q(v) {
  const r = Q(v), l = {
    search_indexing: "Search is indexing this board. Try again when the index is ready.",
    search_verification_budget: "Refine your search to narrow the number of matching issues.",
    search_unavailable: "Search is unavailable on this board.",
    search_candidates_limit: "Refine your search to narrow the number of matching issues.",
    stale_view: "This saved view changed. Select it again to refresh the results."
  }, t = r.code && Object.hasOwn(l, r.code) ? l[r.code] : r.message;
  return { ...r, message: t };
}
const ie = {
  class: "kanban-search",
  "aria-label": "Work issue search"
}, ne = { class: "kanban-search-controls" }, le = ["for"], de = ["for"], ce = {
  key: 0,
  role: "alert"
}, ue = ["aria-busy"], me = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, ve = { key: 0 }, ye = /* @__PURE__ */ M({
  __name: "SearchPanel",
  props: {
    work: {},
    board: {},
    schema: {},
    sequence: {}
  },
  emits: ["open", "denied"],
  setup(v, { expose: r, emit: l }) {
    const t = v, h = l, w = W(), d = N(""), n = N(), _ = P(() => B(d.value, n.value)), I = P(() => X(t.schema)), C = (s) => h("denied", s), m = z(async (s) => {
      const a = await t.work.boardRead(t.board.board_id, "list_views", { limit: 20, after: s });
      return { rows: ee(a.views).filter((o) => o.view && ["kanban_list", "kanban_table"].includes(o.view.type)), after: a.after };
    }, (s) => s.view_id, C), { rows: L, error: y, after: O, pending: E } = m, c = z(async (s) => {
      const a = B(d.value, n.value, s);
      if (!a) return { rows: [] };
      const o = { ...a.body, min_seq: t.sequence };
      return a.view ? ae(await t.work.runView(a.view, o)) : se(t.work, t.board.board_id, o);
    }, (s) => s.id, C), { rows: g, after: U, error: k, loaded: R, pending: T } = c;
    function j(s) {
      d.value = s ?? "", n.value = void 0;
    }
    function D(s) {
      n.value = s, s && (d.value = "");
    }
    function F() {
      return Promise.all([m.load(), _.value ? c.load() : void 0]);
    }
    return r({ refresh: F }), x(() => t.board.board_id, () => {
      d.value = "", n.value = void 0, m.reset(), m.load();
    }, { immediate: !0 }), x([() => d.value.trim(), n, () => t.board.board_id], (s, a, o) => {
      if (c.reset(), !_.value) return;
      const K = setTimeout(c.load, n.value ? 0 : 220);
      o(() => clearTimeout(K));
    }), x(() => t.sequence, () => {
      _.value && R.value && c.load();
    }), (s, a) => (i(), b("section", ie, [
      p("div", ne, [
        p("div", null, [
          p("label", {
            for: e(w) + "-query"
          }, "Search issues", 8, le),
          S(e(te), {
            id: e(w) + "-query",
            type: "search",
            "model-value": d.value,
            placeholder: "Key, title, or description",
            fluid: "",
            "onUpdate:modelValue": j
          }, null, 8, ["id", "model-value"])
        ]),
        p("div", null, [
          p("label", {
            for: e(w) + "-views"
          }, "Saved search", 8, de),
          S(e(oe), {
            "input-id": e(w) + "-views",
            "aria-label": "Saved search",
            "model-value": n.value,
            options: e(L),
            "option-label": "title",
            "option-value": "view_id",
            "aria-busy": e(E),
            placeholder: "Choose a saved search",
            "show-clear": "",
            fluid: "",
            "onUpdate:modelValue": D
          }, {
            footer: A(() => [
              e(y) ? (i(), b("span", ce, "Could not load saved searches.")) : u("", !0),
              e(O) || e(y) ? (i(), f(e(V), {
                key: 1,
                type: "button",
                text: "",
                size: "small",
                label: e(y) ? "Retry" : "Load more saved searches",
                onClick: a[0] || (a[0] = G((o) => e(y) ? e(m).retry() : e(m).load(!0), ["stop"]))
              }, null, 8, ["label"])) : u("", !0)
            ]),
            _: 1
          }, 8, ["input-id", "model-value", "options", "aria-busy"])
        ])
      ]),
      _.value ? (i(), b("div", {
        key: 0,
        class: "kanban-search-results",
        "aria-busy": e(T)
      }, [
        e(k) ? (i(), b("div", me, [
          H($(e(q)(e(k)).message) + " ", 1),
          e(q)(e(k)).code ? (i(), b("small", ve, $(e(q)(e(k)).code), 1)) : u("", !0),
          S(e(V), {
            type: "button",
            label: "Retry search",
            text: "",
            size: "small",
            onClick: a[1] || (a[1] = (o) => e(c).retry())
          })
        ])) : e(R) ? e(g).length ? u("", !0) : (i(), f(Z, {
          key: 2,
          icon: "tabler:search",
          title: "No matching issues.",
          role: "status"
        })) : (i(), f(Y, {
          key: 1,
          variant: "rows",
          label: "Searching issues…"
        })),
        e(g).length ? (i(), f(re, {
          key: 3,
          rows: e(g),
          schema: I.value,
          details: "search",
          label: "Search results",
          onOpen: a[2] || (a[2] = (o) => h("open", o))
        }, null, 8, ["rows", "schema"])) : u("", !0),
        e(U) ? (i(), f(e(V), {
          key: 4,
          type: "button",
          severity: "secondary",
          outlined: "",
          size: "small",
          label: "Load more",
          loading: e(T),
          onClick: a[3] || (a[3] = (o) => e(c).load(!0))
        }, null, 8, ["loading"])) : u("", !0)
      ], 8, ue)) : u("", !0)
    ]));
  }
});
export {
  ye as default
};
