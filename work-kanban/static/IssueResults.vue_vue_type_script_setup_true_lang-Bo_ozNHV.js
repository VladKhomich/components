import { defineComponent as P, computed as h, openBlock as t, createBlock as o, unref as a, withCtx as r, createVNode as u, createElementVNode as b, toDisplayString as p, createElementBlock as y, createCommentVNode as d } from "vue";
import c from "primevue/column";
import B from "primevue/datatable";
import { g as S, y as V, t as m, s as A, Q as D, e as k, j as E, A as I } from "./kanban-page-C3HZZs1E.js";
import { _ as L } from "./IssueStatus.vue_vue_type_script_setup_true_lang-DGHjBxZ-.js";
const j = { class: "kanban-backlog-issue" }, z = ["aria-label", "title", "onClick"], Q = { class: "kanban-backlog-key" }, R = {
  dir: "auto",
  class: "kanban-backlog-summary"
}, T = {
  key: 1,
  class: "kanban-empty-value"
}, q = {
  key: 1,
  class: "kanban-empty-value"
}, F = {
  key: 0,
  class: "kanban-points"
}, G = {
  key: 1,
  class: "kanban-empty-value"
}, U = /* @__PURE__ */ P({
  __name: "IssueResults",
  props: {
    rows: {},
    schema: {},
    label: {},
    details: {}
  },
  emits: ["open"],
  setup(n, { emit: f }) {
    const l = n, v = f, g = h(() => l.schema.fields.find((s) => s.code === "priority")?.options ?? []), x = h(() => l.schema.fields.some((s) => s.code === "story_points")), C = S(() => l.details === "search" ? l.rows.map((s) => k(s.values.assignee)) : []);
    function $(s) {
      return g.value.find((i) => i.id === s.values.priority)?.label;
    }
    function w(s) {
      return l.schema.item_types.find((i) => i.id === s.type)?.title;
    }
    function N(s) {
      const i = l.schema.processes.find((e) => e.id === l.schema.item_types.find((_) => _.id === s.type)?.process);
      return I(i?.states.find((e) => e.id === s.state));
    }
    return (s, i) => (t(), o(a(B), {
      value: n.rows,
      "data-key": "id",
      size: "small",
      class: "kanban-issue-results",
      pt: { table: { "aria-label": n.label } }
    }, {
      default: r(() => [
        u(a(c), { header: "Issue" }, {
          body: r(({ data: e }) => [
            b("div", j, [
              u(V, {
                type: e.type,
                label: w(e)
              }, null, 8, ["type", "label"]),
              b("button", {
                type: "button",
                class: "kanban-backlog-title kanban-result-link kx-focus-outline",
                "aria-label": e.key + " " + a(m)(e),
                title: a(m)(e),
                onClick: (_) => v("open", e.id)
              }, [
                b("span", Q, p(e.key), 1),
                b("span", R, p(a(m)(e)), 1)
              ], 8, z)
            ])
          ]),
          _: 1
        }),
        u(a(c), {
          header: "Status",
          "header-class": "kanban-result-status",
          "body-class": "kanban-result-status"
        }, {
          body: r(({ data: e }) => [
            u(L, {
              label: a(A)(n.schema, e),
              tone: N(e)
            }, null, 8, ["label", "tone"])
          ]),
          _: 1
        }),
        n.details === "search" ? (t(), o(a(c), {
          key: 0,
          header: "Priority",
          "header-class": "kanban-result-extra",
          "body-class": "kanban-result-extra"
        }, {
          body: r(({ data: e }) => [
            typeof e.values.priority == "string" ? (t(), o(D, {
              key: 0,
              priority: e.values.priority,
              label: $(e),
              text: ""
            }, null, 8, ["priority", "label"])) : (t(), y("span", T, "—"))
          ]),
          _: 1
        })) : d("", !0),
        n.details === "search" ? (t(), o(a(c), {
          key: 1,
          header: "Assignee",
          "header-class": "kanban-result-extra",
          "body-class": "kanban-result-extra"
        }, {
          body: r(({ data: e }) => [
            a(k)(e.values.assignee) ? (t(), o(E, {
              key: 0,
              id: a(k)(e.values.assignee).id,
              name: a(C)(e.values.assignee) ?? "Person unavailable",
              text: ""
            }, null, 8, ["id", "name"])) : (t(), y("span", q, "—"))
          ]),
          _: 1
        })) : d("", !0),
        n.details === "planning" && x.value ? (t(), o(a(c), {
          key: 2,
          header: "Points",
          "header-class": "kanban-result-extra",
          "body-class": "kanban-result-extra"
        }, {
          body: r(({ data: e }) => [
            typeof e.values.story_points == "number" ? (t(), y("span", F, p(e.values.story_points), 1)) : (t(), y("span", G, "—"))
          ]),
          _: 1
        })) : d("", !0)
      ]),
      _: 1
    }, 8, ["value", "pt"]));
  }
});
export {
  U as _
};
