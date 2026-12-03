import { defineComponent as S, ref as x, shallowRef as N, onDeactivated as E, openBlock as i, createElementBlock as c, createVNode as s, unref as a, withCtx as l, createElementVNode as r, toDisplayString as y, createBlock as p, createCommentVNode as C, renderSlot as z, createTextVNode as P } from "vue";
import { Icon as V } from "@iconify/vue";
import f from "primevue/button";
import b from "primevue/column";
import A from "primevue/datatable";
import D from "primevue/menu";
import { w as L, l as v, y as T, J as j, m as B, g as M } from "./kanban-page-VhyC4Gw8.js";
import { _ as O } from "./IssueStatus.vue_vue_type_script_setup_true_lang-DGHjBxZ-.js";
const R = ["aria-busy"], q = ["data-backlog-id"], F = ["aria-label", "title", "onClick"], J = { class: "kanban-backlog-key" }, G = {
  class: "kanban-backlog-summary",
  dir: "auto"
}, H = {
  key: 1,
  class: "kanban-empty-value"
}, K = {
  key: 1,
  class: "kanban-empty-value"
}, Q = {
  key: 0,
  class: "kanban-points"
}, U = {
  key: 1,
  class: "kanban-empty-value"
}, W = {
  key: 0,
  class: "kanban-backlog-pager"
}, X = { "aria-current": "page" }, oe = /* @__PURE__ */ S({
  __name: "BacklogTable",
  props: {
    page: {},
    pageIndex: {},
    context: {},
    writable: { type: Boolean },
    canEdit: { type: Boolean },
    fetching: { type: Boolean },
    pendingIds: {},
    person: { type: Function }
  },
  emits: ["open", "page", "edit"],
  setup(t, { expose: I, emit: _ }) {
    const d = _, k = x(), h = N([]), g = x();
    E(() => k.value?.hide());
    function m(o) {
      return typeof o.state == "string" ? o.state : Object.values(o.state).join(", ");
    }
    function $(o, n) {
      h.value = [{ label: "Edit fields", command: () => d("edit", n) }], k.value?.toggle(o);
    }
    function w(o) {
      const n = g.value?.querySelector('[data-backlog-id="' + CSS.escape(o) + '"] button');
      n ? n.focus() : g.value?.focus();
    }
    return I({ restore: w }), (o, n) => (i(), c("section", {
      ref_key: "viewport",
      ref: g,
      class: "kanban-backlog kx-focus-outline",
      "aria-label": "Backlog",
      tabindex: "-1",
      "aria-busy": t.fetching
    }, [
      s(a(A), {
        value: t.page.items,
        "data-key": "id",
        size: "small",
        class: "kanban-backlog-table",
        pt: { table: { "aria-label": "Backlog issues" } }
      }, {
        empty: l(() => [
          z(o.$slots, "empty", {}, () => [
            n[2] || (n[2] = P("No issues in the backlog.", -1))
          ])
        ]),
        default: l(() => [
          s(a(b), { header: "Issue" }, {
            body: l(({ data: e }) => [
              r("div", {
                class: "kanban-backlog-issue",
                "data-backlog-id": e.id
              }, [
                s(L, {
                  type: e.type,
                  label: t.context.typeLabels[e.type]
                }, null, 8, ["type", "label"]),
                r("button", {
                  type: "button",
                  class: "kanban-backlog-title kx-focus-outline",
                  "aria-label": e.key + " " + a(v)(e),
                  title: a(v)(e),
                  onClick: (u) => d("open", e)
                }, [
                  r("span", J, y(e.key), 1),
                  r("span", G, y(a(v)(e)), 1)
                ], 8, F)
              ], 8, q)
            ]),
            _: 1
          }),
          s(a(b), {
            header: "Status",
            "header-class": "kanban-backlog-status",
            "body-class": "kanban-backlog-status"
          }, {
            body: l(({ data: e }) => [
              s(O, {
                label: t.context.statusLabels[m(e)] ?? m(e),
                tone: a(T)(t.context.statuses.find((u) => u.id === m(e)))
              }, null, 8, ["label", "tone"])
            ]),
            _: 1
          }),
          s(a(b), {
            header: "Priority",
            "header-class": "kanban-backlog-secondary",
            "body-class": "kanban-backlog-secondary"
          }, {
            body: l(({ data: e }) => [
              typeof e.values.priority == "string" ? (i(), p(j, {
                key: 0,
                priority: e.values.priority,
                label: t.context.priorityLabels[e.values.priority],
                text: ""
              }, null, 8, ["priority", "label"])) : (i(), c("span", H, "—"))
            ]),
            _: 1
          }),
          s(a(b), {
            header: "Assignee",
            "header-class": "kanban-backlog-secondary",
            "body-class": "kanban-backlog-secondary"
          }, {
            body: l(({ data: e }) => [
              a(B)(e.values.assignee) ? (i(), p(M, {
                key: 0,
                id: a(B)(e.values.assignee).id,
                name: t.person(e),
                text: ""
              }, null, 8, ["id", "name"])) : (i(), c("span", K, "—"))
            ]),
            _: 1
          }),
          s(a(b), {
            header: "Points",
            "header-class": "kanban-backlog-secondary",
            "body-class": "kanban-backlog-secondary"
          }, {
            body: l(({ data: e }) => [
              typeof e.values.story_points == "number" ? (i(), c("span", Q, y(e.values.story_points), 1)) : (i(), c("span", U, "—"))
            ]),
            _: 1
          }),
          t.writable && t.canEdit ? (i(), p(a(b), {
            key: 0,
            "header-class": "kanban-backlog-actions",
            "body-class": "kanban-backlog-actions"
          }, {
            header: l(() => [...n[3] || (n[3] = [
              r("span", { class: "kanban-visually-hidden" }, "Actions", -1)
            ])]),
            body: l(({ data: e }) => [
              s(a(f), {
                "aria-label": "Actions for " + e.key,
                text: "",
                size: "small",
                severity: "secondary",
                disabled: t.pendingIds.has(e.id),
                onClick: (u) => $(u, e)
              }, {
                icon: l(() => [
                  s(a(V), { icon: "tabler:dots" })
                ]),
                _: 1
              }, 8, ["aria-label", "disabled", "onClick"])
            ]),
            _: 1
          })) : C("", !0)
        ]),
        _: 3
      }, 8, ["value"]),
      t.page.after || t.pageIndex ? (i(), c("div", W, [
        s(a(f), {
          label: "Previous",
          text: "",
          size: "small",
          severity: "secondary",
          disabled: !t.pageIndex || t.fetching,
          onClick: n[0] || (n[0] = (e) => d("page", -1))
        }, null, 8, ["disabled"]),
        r("span", X, "Page " + y(t.pageIndex + 1), 1),
        s(a(f), {
          label: "Next",
          text: "",
          size: "small",
          severity: "secondary",
          disabled: !t.page.after || t.fetching,
          onClick: n[1] || (n[1] = (e) => d("page", 1))
        }, null, 8, ["disabled"])
      ])) : C("", !0),
      s(a(D), {
        ref_key: "menu",
        ref: k,
        model: h.value,
        popup: ""
      }, null, 8, ["model"])
    ], 8, R));
  }
});
export {
  oe as default
};
