import { defineComponent as de, useId as ne, useModel as ue, ref as I, shallowRef as ce, computed as b, watch as E, openBlock as r, createBlock as q, unref as a, withCtx as P, createElementVNode as m, withModifiers as G, createElementBlock as y, createTextVNode as H, toDisplayString as J, createCommentVNode as h, createVNode as S, Fragment as N, renderList as O, normalizeClass as ve, mergeModels as X } from "vue";
import { Icon as pe } from "@iconify/vue";
import { _ as me } from "./Disclosure.vue_vue_type_script_setup_true_lang-Dr2H22gw.js";
import T from "primevue/button";
import fe from "primevue/dialog";
import Y from "primevue/select";
import { _ as $ } from "./FieldControl.vue_vue_type_script_setup_true_lang-Da-dqHhZ.js";
import { f as be, i as ye, c as _e, u as he, t as ke, a as Z, b as j, K as we, d as ge, q as Ve } from "./kanban-page-C3HZZs1E.js";
function ae(s) {
  return s.item_types.filter((c) => c.id !== "sprint" && c.id !== "milestone");
}
function U(s) {
  return !!s?.parent_types.length && !s.parent_types.includes(!1);
}
function ee(s) {
  return ae(s).find((c) => !U(c));
}
function qe(s, c) {
  const i = s.processes.find((t) => t.id === c?.process), C = i?.states.find((t) => t.id === i.initial), v = new Set(C?.require ?? []), f = be(s, c, C?.require).filter((t) => !t.transition_only && !t.formula && !t.rollup);
  return {
    required: f.filter((t) => v.has(t.code)),
    optional: f.filter((t) => !v.has(t.code))
  };
}
function Ce(s, c) {
  return {
    where: { field: "type", op: "in", value: s.parent_types.filter((i) => typeof i == "string") },
    limit: ye,
    ...c === void 0 ? {} : { after: c }
  };
}
const xe = { class: "kanban-modal-heading" }, Ie = { class: "kx-modal-head-icon" }, Pe = { class: "kx-modal-head-text" }, Se = ["id"], Ue = ["id"], Me = {
  key: 0,
  class: "kx-notice error",
  role: "alert"
}, Be = { key: 0 }, Ee = { class: "issue-create-context" }, Ne = { class: "issue-create-field" }, Oe = ["for"], Te = {
  key: 0,
  class: "issue-create-field"
}, $e = ["for"], je = {
  key: 0,
  "aria-hidden": "true"
}, Re = {
  key: 0,
  role: "alert"
}, Fe = {
  key: 1,
  class: "issue-create-support"
}, Le = { class: "issue-create-form" }, Je = /* @__PURE__ */ de({
  __name: "CreateIssue",
  props: /* @__PURE__ */ X({
    board: {},
    schema: {},
    work: {}
  }, {
    visible: { type: Boolean, required: !0 },
    visibleModifiers: {}
  }),
  emits: /* @__PURE__ */ X(["created", "denied"], ["update:visible"]),
  setup(s, { emit: c }) {
    const i = s, C = c, v = ne(), f = ue(s, "visible"), t = I(!1), d = I(!1), x = I(), k = I(), n = I({}), _ = ce(), w = b(() => _e(i.schema)), R = b(() => ae(w.value)), p = b(() => R.value.find((e) => e.id === x.value)), le = b(() => p.value?.parent_types.filter((e) => typeof e == "string") ?? []), V = b(() => qe(w.value, p.value)), F = ["description", "priority", "assignee"], L = b(() => F.flatMap((e) => V.value.optional.filter((o) => o.code === e))), z = b(() => V.value.optional.filter((e) => !F.includes(e.code))), g = he(
      (e) => p.value ? Ve(i.work, i.board.board_id, Ce(p.value, e)) : Promise.resolve({ rows: [] }),
      (e) => e.id
    ), { rows: te, after: oe, pending: se, error: M } = g, ie = b(() => te.value.map((e) => ({ id: e.id, label: e.key + " · " + ke(e) }))), D = b(() => !p.value || U(p.value) && !k.value || V.value.required.some((e) => !Z(n.value[e.code]) || typeof n.value[e.code] == "string" && !String(n.value[e.code]).trim())), K = /* @__PURE__ */ new Map();
    function Q(e) {
      let o = K.get(e);
      return o || (o = new we((l) => ge(i.work, e, l)), K.set(e, o)), o;
    }
    function B(e) {
      x.value = e;
      const o = new Set([...V.value.required, ...V.value.optional].map((l) => l.code));
      n.value = Object.fromEntries(Object.entries(n.value).filter(([l]) => o.has(l))), k.value = void 0, _.value = void 0, g.reset();
    }
    E(() => i.board.board_id, () => {
      f.value = !1, x.value = void 0, k.value = void 0, n.value = {}, _.value = void 0, t.value = !1, d.value = Q(i.board.board_id).uncertain, g.reset();
    }), E(() => i.board.access.write, (e) => {
      e || (f.value = !1);
    }), E(f, (e) => {
      e && !p.value && B(ee(w.value)?.id);
    }, { immediate: !0 });
    function W(e) {
      (e || !t.value && !d.value) && (f.value = e);
    }
    async function re() {
      if (t.value || !i.board.access.write || !d.value && D.value) return;
      const e = i.board.board_id, o = Object.fromEntries(Object.entries(n.value).filter(([, u]) => Z(u)));
      typeof o.title == "string" && (o.title = o.title.trim());
      const l = Q(e);
      t.value = !0, _.value = void 0;
      try {
        const u = await l.submit({
          ops: [{ op: "create", type: x.value, values: o, ...k.value ? { parent: k.value } : {} }]
        });
        if (e !== i.board.board_id) return;
        const A = u.outcomes[0]?.item;
        f.value = !1, n.value = {}, B(ee(w.value)?.id), A && C("created", A, u.seq ?? u.as_of);
      } catch (u) {
        if (e !== i.board.board_id) return;
        _.value = u, C("denied", u);
      } finally {
        e === i.board.board_id && (t.value = !1, d.value = l.uncertain);
      }
    }
    return (e, o) => (r(), q(a(fe), {
      visible: f.value,
      modal: "",
      draggable: !1,
      closable: !t.value && !d.value,
      "close-on-escape": !t.value && !d.value,
      "aria-labelledby": a(v) + "-heading",
      style: { width: "min(35rem, calc(100% - 1.5rem))" },
      "onUpdate:visible": W
    }, {
      header: P(() => [
        m("div", xe, [
          m("span", Ie, [
            S(a(pe), {
              icon: "tabler:plus",
              "aria-hidden": "true"
            })
          ]),
          m("span", Pe, [
            m("span", {
              class: "kx-modal-head-title",
              id: a(v) + "-heading"
            }, "Create issue", 8, Se)
          ])
        ])
      ]),
      footer: P(() => [
        S(a(T), {
          type: "button",
          label: "Cancel",
          severity: "secondary",
          outlined: "",
          disabled: t.value || d.value,
          onClick: o[3] || (o[3] = (l) => W(!1))
        }, null, 8, ["disabled"]),
        S(a(T), {
          type: "submit",
          form: a(v) + "-form",
          label: d.value ? "Retry creation" : "Create issue",
          loading: t.value,
          disabled: !d.value && D.value
        }, null, 8, ["form", "label", "loading", "disabled"])
      ]),
      default: P(() => [
        m("form", {
          id: a(v) + "-form",
          class: "issue-create-form",
          onSubmit: G(re, ["prevent"])
        }, [
          _.value ? (r(), y("div", Me, [
            H(J(a(j)(_.value, w.value).message) + " ", 1),
            a(j)(_.value, w.value).code ? (r(), y("small", Be, J(a(j)(_.value, w.value).code), 1)) : h("", !0)
          ])) : h("", !0),
          m("div", Ee, [
            m("div", Ne, [
              m("label", {
                for: a(v) + "-type"
              }, "Issue type", 8, Oe),
              S(a(Y), {
                class: "issue-field-select",
                "input-id": a(v) + "-type",
                "aria-label": "Issue type",
                "model-value": x.value,
                options: R.value,
                "option-label": "title",
                "option-value": "id",
                fluid: "",
                disabled: t.value || d.value,
                "onUpdate:modelValue": B
              }, null, 8, ["input-id", "model-value", "options", "disabled"])
            ]),
            le.value.length ? (r(), y("div", Te, [
              m("label", {
                for: a(v) + "-parent"
              }, [
                o[4] || (o[4] = H("Parent ", -1)),
                a(U)(p.value) ? (r(), y("span", je, "*")) : h("", !0)
              ], 8, $e),
              S(a(Y), {
                modelValue: k.value,
                "onUpdate:modelValue": o[1] || (o[1] = (l) => k.value = l),
                class: "issue-field-select",
                "input-id": a(v) + "-parent",
                "aria-label": "Parent",
                "aria-required": a(U)(p.value),
                options: ie.value,
                "option-label": "label",
                "option-value": "id",
                filter: "",
                fluid: "",
                placeholder: "Select a parent",
                "show-clear": !a(U)(p.value),
                disabled: t.value || d.value,
                loading: a(se),
                "empty-message": "No eligible parents",
                onShow: o[2] || (o[2] = (l) => !a(g).loaded.value && a(g).load())
              }, {
                footer: P(() => [
                  a(M) ? (r(), y("span", Re, "Could not load eligible parents.")) : h("", !0),
                  a(oe) || a(M) ? (r(), q(a(T), {
                    key: 1,
                    type: "button",
                    size: "small",
                    text: "",
                    label: a(M) ? "Retry" : "Load more parents",
                    onClick: o[0] || (o[0] = G((l) => a(M) ? a(g).retry() : a(g).load(!0), ["stop"]))
                  }, null, 8, ["label"])) : h("", !0)
                ]),
                _: 1
              }, 8, ["modelValue", "input-id", "aria-required", "options", "show-clear", "disabled", "loading"])
            ])) : h("", !0)
          ]),
          (r(!0), y(N, null, O(V.value.required, (l) => (r(), q($, {
            key: l.code,
            modelValue: n.value[l.code],
            "onUpdate:modelValue": (u) => n.value[l.code] = u,
            field: l,
            board: s.board.board_id,
            work: s.work,
            required: "",
            disabled: t.value || d.value,
            autofocus: l.code === "title"
          }, null, 8, ["modelValue", "onUpdate:modelValue", "field", "board", "work", "disabled", "autofocus"]))), 128)),
          L.value.length ? (r(), y("div", Fe, [
            (r(!0), y(N, null, O(L.value, (l) => (r(), q($, {
              key: l.code,
              modelValue: n.value[l.code],
              "onUpdate:modelValue": (u) => n.value[l.code] = u,
              class: ve({ "issue-create-wide": l.code === "description" }),
              field: l,
              board: s.board.board_id,
              work: s.work,
              disabled: t.value || d.value
            }, null, 8, ["modelValue", "onUpdate:modelValue", "class", "field", "board", "work", "disabled"]))), 128))
          ])) : h("", !0),
          z.value.length ? (r(), q(me, {
            key: 2,
            label: "More fields"
          }, {
            default: P(() => [
              m("div", Le, [
                (r(!0), y(N, null, O(z.value, (l) => (r(), q($, {
                  key: l.code,
                  modelValue: n.value[l.code],
                  "onUpdate:modelValue": (u) => n.value[l.code] = u,
                  field: l,
                  board: s.board.board_id,
                  work: s.work,
                  disabled: t.value || d.value
                }, null, 8, ["modelValue", "onUpdate:modelValue", "field", "board", "work", "disabled"]))), 128))
              ])
            ]),
            _: 1
          })) : h("", !0)
        ], 40, Ue)
      ]),
      _: 1
    }, 8, ["visible", "closable", "close-on-escape", "aria-labelledby"]));
  }
});
export {
  Je as default
};
