import { defineComponent as N, shallowRef as x, ref as g, computed as R, watch as S, openBlock as l, createBlock as w, unref as o, withCtx as z, createElementBlock as n, createCommentVNode as u, createTextVNode as U, toDisplayString as h, createVNode as E, Fragment as B, createElementVNode as F, withModifiers as L, renderList as O, resolveDynamicComponent as $ } from "vue";
import p from "primevue/button";
import j from "primevue/dialog";
import { R as I, L as f, S as M } from "./kanban-page-CMPCMz6K.js";
const P = {
  key: 0,
  class: "kx-loading",
  role: "status"
}, T = {
  key: 1,
  class: "kx-notice error",
  role: "alert"
}, q = {
  key: 0,
  class: "kx-notice error kanban-view-notice",
  role: "alert"
}, A = { key: 0 }, G = { key: 2 }, W = /* @__PURE__ */ N({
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
  setup(e, { emit: V }) {
    const s = e, c = V, i = x(), m = g({}), v = x(), k = g(!1), C = g(0), b = R(() => s.fields.filter((r) => ["story_points", "assignee"].includes(r.code) && i.value?.access.write && i.value.field_edit?.[r.code] === "editable"));
    S(C, async (r, a, t) => {
      let d = !0;
      t(() => {
        d = !1;
      }), v.value = void 0, k.value = !0;
      try {
        const y = await I(s.work, s.board, s.item.id);
        d && (i.value = y);
      } catch (y) {
        d && (v.value = y);
      } finally {
        d && (k.value = !1);
      }
    }, { immediate: !0 });
    function D() {
      if (!i.value || s.locked) return;
      const r = M(i.value, m.value, b.value.map((a) => a.code));
      r ? c("apply", [r]) : c("close");
    }
    return (r, a) => (l(), w(o(j), {
      visible: !0,
      modal: "",
      closable: !e.pending,
      "close-on-escape": !e.pending,
      class: "kanban-row-dialog",
      header: "Edit " + e.item.key,
      "onUpdate:visible": a[2] || (a[2] = (t) => {
        t || c("close");
      })
    }, {
      default: z(() => [
        k.value ? (l(), n("p", P, "Checking editable fields…")) : u("", !0),
        v.value ? (l(), n("div", T, [
          U(h(o(f)(v.value).message) + " ", 1),
          E(o(p), {
            label: "Retry",
            text: "",
            size: "small",
            onClick: a[0] || (a[0] = (t) => C.value++)
          })
        ])) : !k.value && i.value ? (l(), n(B, { key: 2 }, [
          e.mutationError ? (l(), n("div", q, [
            F("span", null, h(o(f)(e.mutationError).message), 1),
            o(f)(e.mutationError).code ? (l(), n("small", A, h(o(f)(e.mutationError).code), 1)) : u("", !0),
            e.locked ? (l(), w(o(p), {
              key: 1,
              label: "Retry write",
              text: "",
              size: "small",
              disabled: e.pending,
              onClick: a[1] || (a[1] = (t) => c("retry"))
            }, null, 8, ["disabled"])) : u("", !0)
          ])) : u("", !0),
          b.value.length ? (l(), n("form", {
            key: 1,
            class: "kanban-row-form",
            onSubmit: L(D, ["prevent"])
          }, [
            (l(!0), n(B, null, O(b.value, (t) => (l(), w($(e.fieldControl), {
              key: t.code,
              field: t,
              board: e.board,
              work: e.work,
              "model-value": Object.hasOwn(m.value, t.code) ? m.value[t.code] : i.value.item.values[t.code],
              disabled: e.pending || e.locked,
              "onUpdate:modelValue": (d) => {
                m.value[t.code] = d ?? null;
              }
            }, null, 8, ["field", "board", "work", "model-value", "disabled", "onUpdate:modelValue"]))), 128)),
            E(o(p), {
              type: "submit",
              label: "Save",
              size: "small",
              loading: e.pending,
              disabled: e.locked
            }, null, 8, ["loading", "disabled"])
          ], 32)) : (l(), n("p", G, "Points and assignee are read-only."))
        ], 64)) : u("", !0)
      ]),
      _: 1
    }, 8, ["closable", "close-on-escape", "header"]));
  }
});
export {
  W as default
};
