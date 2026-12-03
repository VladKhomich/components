import { defineComponent as V, shallowRef as E, ref as w, computed as S, watch as j, openBlock as a, createBlock as h, unref as s, withCtx as D, createElementBlock as d, createCommentVNode as v, createTextVNode as z, toDisplayString as p, createVNode as O, Fragment as B, createElementVNode as R, withModifiers as U, renderList as F, resolveDynamicComponent as I } from "vue";
import x from "primevue/button";
import J from "primevue/dialog";
import { I as $, H as b } from "./kanban-page-VhyC4Gw8.js";
function H(e, k, c) {
  const n = {}, t = [];
  for (const o of c) {
    if (e.field_edit?.[o] !== "editable" || !Object.hasOwn(k, o)) continue;
    const u = e.item.values[o], i = k[o];
    JSON.stringify(u) !== JSON.stringify(i) && (i === null || i === "" ? u != null && t.push(o) : n[o] = i);
  }
  if (!(!Object.keys(n).length && !t.length))
    return {
      op: "set",
      item: e.item.id,
      expect_version: e.item.version,
      ...Object.keys(n).length ? { values: n } : {},
      ...t.length ? { clear: t } : {}
    };
}
const L = {
  key: 0,
  class: "kx-loading",
  role: "status"
}, M = {
  key: 1,
  class: "kx-notice error",
  role: "alert"
}, P = {
  key: 0,
  class: "kx-notice error kanban-view-notice",
  role: "alert"
}, T = { key: 0 }, q = { key: 2 }, W = /* @__PURE__ */ V({
  __name: "BacklogEditor",
  props: {
    board: {},
    work: {},
    item: {},
    fields: {},
    fieldControl: {},
    pending: { type: Boolean },
    locked: { type: Boolean },
    mutationError: {}
  },
  emits: ["close", "apply", "retry"],
  setup(e, { emit: k }) {
    const c = e, n = k, t = E(), o = w({}), u = E(), i = w(!1), C = w(0), y = S(() => c.fields.filter((m) => ["story_points", "assignee"].includes(m.code) && t.value?.access.write && t.value.field_edit?.[m.code] === "editable"));
    j(C, async (m, r, l) => {
      let f = !0;
      l(() => {
        f = !1;
      }), u.value = void 0, i.value = !0;
      try {
        const g = await $(c.work, c.board, c.item.id);
        f && (t.value = g);
      } catch (g) {
        f && (u.value = g);
      } finally {
        f && (i.value = !1);
      }
    }, { immediate: !0 });
    function N() {
      if (!t.value || c.locked) return;
      const m = H(t.value, o.value, y.value.map((r) => r.code));
      m ? n("apply", [m]) : n("close");
    }
    return (m, r) => (a(), h(s(J), {
      visible: !0,
      modal: "",
      closable: !e.pending,
      "close-on-escape": !e.pending,
      class: "kanban-row-dialog",
      header: "Edit " + e.item.key,
      "onUpdate:visible": r[2] || (r[2] = (l) => {
        l || n("close");
      })
    }, {
      default: D(() => [
        i.value ? (a(), d("p", L, "Checking editable fields…")) : v("", !0),
        u.value ? (a(), d("div", M, [
          z(p(s(b)(u.value).message) + " ", 1),
          O(s(x), {
            label: "Retry",
            text: "",
            size: "small",
            onClick: r[0] || (r[0] = (l) => C.value++)
          })
        ])) : !i.value && t.value ? (a(), d(B, { key: 2 }, [
          e.mutationError ? (a(), d("div", P, [
            R("span", null, p(s(b)(e.mutationError).message), 1),
            s(b)(e.mutationError).code ? (a(), d("small", T, p(s(b)(e.mutationError).code), 1)) : v("", !0),
            e.locked ? (a(), h(s(x), {
              key: 1,
              label: "Retry write",
              text: "",
              size: "small",
              disabled: e.pending,
              onClick: r[1] || (r[1] = (l) => n("retry"))
            }, null, 8, ["disabled"])) : v("", !0)
          ])) : v("", !0),
          y.value.length ? (a(), d("form", {
            key: 1,
            class: "kanban-row-form",
            onSubmit: U(N, ["prevent"])
          }, [
            (a(!0), d(B, null, F(y.value, (l) => (a(), h(I(e.fieldControl), {
              key: l.code,
              field: l,
              board: e.board,
              work: e.work,
              "model-value": Object.hasOwn(o.value, l.code) ? o.value[l.code] : t.value.item.values[l.code],
              disabled: e.pending || e.locked,
              "onUpdate:modelValue": (f) => {
                o.value[l.code] = f ?? null;
              }
            }, null, 8, ["field", "board", "work", "model-value", "disabled", "onUpdate:modelValue"]))), 128)),
            O(s(x), {
              type: "submit",
              label: "Save",
              size: "small",
              loading: e.pending,
              disabled: e.locked
            }, null, 8, ["loading", "disabled"])
          ], 32)) : (a(), d("p", q, "Points and assignee are read-only."))
        ], 64)) : v("", !0)
      ]),
      _: 1
    }, 8, ["closable", "close-on-escape", "header"]));
  }
});
export {
  W as default
};
