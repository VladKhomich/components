import { defineComponent as _, ref as $, shallowRef as j, onScopeDispose as q, onDeactivated as F, openBlock as c, createElementBlock as b, createVNode as s, unref as n, withCtx as l, createElementVNode as d, toDisplayString as f, createBlock as B, createCommentVNode as E, renderSlot as M, createTextVNode as R } from "vue";
import { Icon as T } from "@iconify/vue";
import w from "primevue/button";
import u from "primevue/column";
import O from "primevue/datatable";
import Q from "primevue/menu";
import { y as G, n as I, A as H, Q as J, o as N, j as K, L as U } from "./kanban-page-mqKZ-U8f.js";
import { _ as W } from "./IssueStatus.vue_vue_type_script_setup_true_lang-DGHjBxZ-.js";
const X = ["aria-busy"], Y = ["data-backlog-id"], Z = ["aria-label", "title", "onClick"], ee = { class: "kanban-backlog-key" }, ae = {
  class: "kanban-backlog-summary",
  dir: "auto"
}, ne = {
  key: 1,
  class: "kanban-empty-value"
}, te = {
  key: 1,
  class: "kanban-empty-value"
}, se = {
  key: 0,
  class: "kanban-points"
}, le = {
  key: 1,
  class: "kanban-empty-value"
}, oe = {
  key: 0,
  class: "kanban-backlog-pager"
}, ie = { "aria-current": "page" }, ge = /* @__PURE__ */ _({
  __name: "BacklogTable",
  props: {
    page: {},
    pageIndex: {},
    context: {},
    writable: { type: Boolean },
    canEdit: { type: Boolean },
    planning: { type: Boolean },
    fetching: { type: Boolean },
    pendingIds: {},
    person: { type: Function },
    sprints: { type: Function }
  },
  emits: ["open", "page", "edit", "apply"],
  setup(a, { expose: D, emit: L }) {
    const g = a, y = L, v = $(), m = j([]), h = $();
    let k = 0;
    q(() => {
      k++;
    }), F(() => {
      k++, v.value?.hide();
    });
    function x(o) {
      return typeof o.state == "string" ? o.state : Object.values(o.state).join(", ");
    }
    function z(o, t) {
      const e = ++k, i = g.canEdit ? [{ label: "Edit fields", command: () => y("edit", t) }] : [];
      m.value = g.planning ? [...i, { label: "Checking eligible sprints…", disabled: !0 }] : i, v.value?.toggle(o), g.planning && S();
      async function S(P, V = []) {
        try {
          const p = await g.sprints(t.id, P);
          if (e !== k) return;
          const C = [...V, ...p.choices];
          m.value = [
            ...i,
            ...C.map((r) => ({
              label: "Move to " + r.label,
              disabled: !r.operation,
              command: () => {
                r.operation && y("apply", [r.operation]);
              }
            })),
            ...C.length ? [] : [{ label: "No eligible sprints", disabled: !0 }],
            ...p.after ? [{ label: "Load more sprints", command: (r) => {
              r.originalEvent.preventDefault(), S(p.after, C);
            } }] : []
          ];
        } catch (p) {
          e === k && (m.value = [...i, { label: U(p).message, disabled: !0 }]);
        }
      }
    }
    function A(o) {
      const t = h.value?.querySelector('[data-backlog-id="' + CSS.escape(o) + '"] button');
      t ? t.focus() : h.value?.focus();
    }
    return D({ restore: A }), (o, t) => (c(), b("section", {
      ref_key: "viewport",
      ref: h,
      class: "kanban-backlog kx-focus-outline",
      "aria-label": "Backlog",
      tabindex: "-1",
      "aria-busy": a.fetching
    }, [
      s(n(O), {
        value: a.page.items,
        "data-key": "id",
        size: "small",
        class: "kanban-backlog-table",
        pt: { table: { "aria-label": "Backlog issues" } }
      }, {
        empty: l(() => [
          M(o.$slots, "empty", {}, () => [
            t[2] || (t[2] = R("No issues in the backlog.", -1))
          ])
        ]),
        default: l(() => [
          s(n(u), { header: "Issue" }, {
            body: l(({ data: e }) => [
              d("div", {
                class: "kanban-backlog-issue",
                "data-backlog-id": e.id
              }, [
                s(G, {
                  type: e.type,
                  label: a.context.typeLabels[e.type]
                }, null, 8, ["type", "label"]),
                d("button", {
                  type: "button",
                  class: "kanban-backlog-title kx-focus-outline",
                  "aria-label": e.key + " " + n(I)(e),
                  title: n(I)(e),
                  onClick: (i) => y("open", e)
                }, [
                  d("span", ee, f(e.key), 1),
                  d("span", ae, f(n(I)(e)), 1)
                ], 8, Z)
              ], 8, Y)
            ]),
            _: 1
          }),
          s(n(u), {
            header: "Status",
            "header-class": "kanban-backlog-status",
            "body-class": "kanban-backlog-status"
          }, {
            body: l(({ data: e }) => [
              s(W, {
                label: a.context.statusLabels[x(e)] ?? x(e),
                tone: n(H)(a.context.statuses.find((i) => i.id === x(e)))
              }, null, 8, ["label", "tone"])
            ]),
            _: 1
          }),
          s(n(u), {
            header: "Priority",
            "header-class": "kanban-backlog-secondary",
            "body-class": "kanban-backlog-secondary"
          }, {
            body: l(({ data: e }) => [
              typeof e.values.priority == "string" ? (c(), B(J, {
                key: 0,
                priority: e.values.priority,
                label: a.context.priorityLabels[e.values.priority],
                text: ""
              }, null, 8, ["priority", "label"])) : (c(), b("span", ne, "—"))
            ]),
            _: 1
          }),
          s(n(u), {
            header: "Assignee",
            "header-class": "kanban-backlog-secondary",
            "body-class": "kanban-backlog-secondary"
          }, {
            body: l(({ data: e }) => [
              n(N)(e.values.assignee) ? (c(), B(K, {
                key: 0,
                id: n(N)(e.values.assignee).id,
                name: a.person(e),
                text: ""
              }, null, 8, ["id", "name"])) : (c(), b("span", te, "—"))
            ]),
            _: 1
          }),
          s(n(u), {
            header: "Points",
            "header-class": "kanban-backlog-secondary",
            "body-class": "kanban-backlog-secondary"
          }, {
            body: l(({ data: e }) => [
              typeof e.values.story_points == "number" ? (c(), b("span", se, f(e.values.story_points), 1)) : (c(), b("span", le, "—"))
            ]),
            _: 1
          }),
          a.writable && (a.canEdit || a.planning) ? (c(), B(n(u), {
            key: 0,
            "header-class": "kanban-backlog-actions",
            "body-class": "kanban-backlog-actions"
          }, {
            header: l(() => [...t[3] || (t[3] = [
              d("span", { class: "kanban-visually-hidden" }, "Actions", -1)
            ])]),
            body: l(({ data: e }) => [
              s(n(w), {
                "aria-label": "Actions for " + e.key,
                text: "",
                size: "small",
                severity: "secondary",
                disabled: a.pendingIds.has(e.id),
                onClick: (i) => z(i, e)
              }, {
                icon: l(() => [
                  s(n(T), { icon: "tabler:dots" })
                ]),
                _: 1
              }, 8, ["aria-label", "disabled", "onClick"])
            ]),
            _: 1
          })) : E("", !0)
        ]),
        _: 3
      }, 8, ["value"]),
      a.page.after || a.pageIndex ? (c(), b("div", oe, [
        s(n(w), {
          label: "Previous",
          text: "",
          size: "small",
          severity: "secondary",
          disabled: !a.pageIndex || a.fetching,
          onClick: t[0] || (t[0] = (e) => y("page", -1))
        }, null, 8, ["disabled"]),
        d("span", ie, "Page " + f(a.pageIndex + 1), 1),
        s(n(w), {
          label: "Next",
          text: "",
          size: "small",
          severity: "secondary",
          disabled: !a.page.after || a.fetching,
          onClick: t[1] || (t[1] = (e) => y("page", 1))
        }, null, 8, ["disabled"])
      ])) : E("", !0),
      s(n(Q), {
        ref_key: "menu",
        ref: v,
        model: m.value,
        popup: ""
      }, null, 8, ["model"])
    ], 8, X));
  }
});
export {
  ge as default
};
