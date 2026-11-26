import { defineComponent as a, openBlock as n, createElementBlock as s, createElementVNode as e, toDisplayString as o } from "vue";
const l = { class: "kanban-status-value" }, c = ["data-status-tone"], p = /* @__PURE__ */ a({
  __name: "IssueStatus",
  props: {
    label: {},
    tone: {}
  },
  setup(t) {
    return (u, r) => (n(), s("span", l, [
      e("span", {
        class: "kanban-column-signal",
        "data-status-tone": t.tone,
        "aria-hidden": "true"
      }, null, 8, c),
      e("span", null, o(t.label), 1)
    ]));
  }
});
export {
  p as _
};
