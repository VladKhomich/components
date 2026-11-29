import { defineComponent as W, useId as A, ref as P, computed as $, watch as S, openBlock as r, createElementBlock as v, createElementVNode as b, unref as e, createVNode as V, withCtx as G, createCommentVNode as u, createBlock as w, withModifiers as H, createTextVNode as J, toDisplayString as z } from "vue";
import { i as Q, L as X, c as Y, u as B, z as Z, N as ee, C as ae, O as te } from "./kanban-page-CMPCMz6K.js";
import C from "primevue/button";
import se from "primevue/inputtext";
import oe from "primevue/select";
import { _ as re } from "./IssueResults.vue_vue_type_script_setup_true_lang-CXTVr5P6.js";
function L(h, i, l) {
  const s = h.trim(), p = { limit: Q, ...l === void 0 ? {} : { after: l } };
  if (i) return { view: i, body: p };
  if (s) return { body: { ...p, where: { match: s } } };
}
function q(h) {
  const i = X(h), l = {
    search_indexing: "Search is indexing this board. Try again when the index is ready.",
    search_unavailable: "Search is unavailable on this board.",
    search_candidates_limit: "Refine your search to narrow the number of matching issues.",
    stale_view: "This saved view changed. Select it again to refresh the results."
  }, s = i.code && Object.hasOwn(l, i.code) ? l[i.code] : i.message;
  return { ...i, message: s };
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
}, ve = { key: 0 }, he = {
  key: 2,
  class: "kx-notice",
  role: "status"
}, ke = /* @__PURE__ */ W({
  __name: "SearchPanel",
  props: {
    work: {},
    board: {},
    schema: {},
    sequence: {}
  },
  emits: ["open", "denied"],
  setup(h, { expose: i, emit: l }) {
    const s = h, p = l, f = A(), d = P(""), n = P(), _ = $(() => L(d.value, n.value)), O = $(() => Y(s.schema)), T = (t) => p("denied", t), m = B(async (t) => {
      const a = await s.work.boardRead(s.board.board_id, "list_views", { limit: 20, after: t });
      return { rows: ae(a.views).filter((o) => o.view && ["kanban_list", "kanban_table"].includes(o.view.type)), after: a.after };
    }, (t) => t.view_id, T), { rows: E, error: y, after: I, pending: U } = m, c = B(async (t) => {
      const a = L(d.value, n.value, t);
      if (!a) return { rows: [] };
      const o = { ...a.body, min_seq: s.sequence }, x = a.view ? await s.work.runView(a.view, o) : await s.work.boardRead(s.board.board_id, "query", o);
      return te(x, !0);
    }, (t) => t.id, T), { rows: g, after: j, error: k, loaded: R, pending: N, incomplete: D } = c;
    function F(t) {
      d.value = t ?? "", n.value = void 0;
    }
    function K(t) {
      n.value = t, t && (d.value = "");
    }
    function M() {
      return Promise.all([m.load(), _.value ? c.load() : void 0]);
    }
    return i({ refresh: M }), S(() => s.board.board_id, () => {
      d.value = "", n.value = void 0, m.reset(), m.load();
    }, { immediate: !0 }), S([() => d.value.trim(), n, () => s.board.board_id], (t, a, o) => {
      if (c.reset(), !_.value) return;
      const x = setTimeout(c.load, n.value ? 0 : 220);
      o(() => clearTimeout(x));
    }), S(() => s.sequence, () => {
      _.value && R.value && c.load();
    }), (t, a) => (r(), v("section", ie, [
      b("div", ne, [
        b("div", null, [
          b("label", {
            for: e(f) + "-query"
          }, "Search issues", 8, le),
          V(e(se), {
            id: e(f) + "-query",
            type: "search",
            "model-value": d.value,
            placeholder: "Key, title, or description",
            fluid: "",
            "onUpdate:modelValue": F
          }, null, 8, ["id", "model-value"])
        ]),
        b("div", null, [
          b("label", {
            for: e(f) + "-views"
          }, "Saved search", 8, de),
          V(e(oe), {
            "input-id": e(f) + "-views",
            "aria-label": "Saved search",
            "model-value": n.value,
            options: e(E),
            "option-label": "title",
            "option-value": "view_id",
            "aria-busy": e(U),
            placeholder: "Choose a saved search",
            "show-clear": "",
            fluid: "",
            "onUpdate:modelValue": K
          }, {
            footer: G(() => [
              e(y) ? (r(), v("span", ce, "Could not load saved searches.")) : u("", !0),
              e(I) || e(y) ? (r(), w(e(C), {
                key: 1,
                type: "button",
                text: "",
                size: "small",
                label: e(y) ? "Retry" : "Load more saved searches",
                onClick: a[0] || (a[0] = H((o) => e(y) ? e(m).retry() : e(m).load(!0), ["stop"]))
              }, null, 8, ["label"])) : u("", !0)
            ]),
            _: 1
          }, 8, ["input-id", "model-value", "options", "aria-busy"])
        ])
      ]),
      _.value ? (r(), v("div", {
        key: 0,
        class: "kanban-search-results",
        "aria-busy": e(N)
      }, [
        e(k) ? (r(), v("div", me, [
          J(z(e(q)(e(k)).message) + " ", 1),
          e(q)(e(k)).code ? (r(), v("small", ve, z(e(q)(e(k)).code), 1)) : u("", !0),
          V(e(C), {
            type: "button",
            label: "Retry search",
            text: "",
            size: "small",
            onClick: a[1] || (a[1] = (o) => e(c).retry())
          })
        ])) : e(R) ? e(D) ? (r(), v("p", he, "Search returned partial results. Try a narrower search.")) : e(g).length ? u("", !0) : (r(), w(ee, {
          key: 3,
          icon: "tabler:search",
          title: "No matching issues.",
          role: "status"
        })) : (r(), w(Z, {
          key: 1,
          variant: "rows",
          label: "Searching issues…"
        })),
        e(g).length ? (r(), w(re, {
          key: 4,
          rows: e(g),
          schema: O.value,
          details: "search",
          label: "Search results",
          onOpen: a[2] || (a[2] = (o) => p("open", o))
        }, null, 8, ["rows", "schema"])) : u("", !0),
        e(j) ? (r(), w(e(C), {
          key: 5,
          type: "button",
          severity: "secondary",
          outlined: "",
          size: "small",
          label: "Load more",
          loading: e(N),
          onClick: a[3] || (a[3] = (o) => e(c).load(!0))
        }, null, 8, ["loading"])) : u("", !0)
      ], 8, ue)) : u("", !0)
    ]));
  }
});
export {
  ke as default
};
