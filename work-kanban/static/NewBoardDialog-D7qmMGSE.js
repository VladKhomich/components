import { defineComponent as I, useId as K, ref as _, shallowRef as B, computed as T, watch as E, openBlock as v, createBlock as A, unref as a, withCtx as V, createElementVNode as r, withModifiers as G, createVNode as h, createElementBlock as b, createCommentVNode as k, toDisplayString as g, createTextVNode as P } from "vue";
import { Icon as S } from "@iconify/vue";
import { F as Z, G as $, W as z, H as R, D as H } from "./kanban-page-VhyC4Gw8.js";
import N from "primevue/button";
import M from "primevue/dialog";
import W from "primevue/inputtext";
class j {
  constructor(n, t) {
    this.create = n, this.key = t;
  }
  readiness = { enabled: !1 };
  request;
  get awaitingConfirmation() {
    return this.request !== void 0;
  }
  configure(n) {
    const t = n.packs.find((e) => e.id === Z), s = n.can_create_board ? t ? t.problem || t.plugins?.some((e) => !e.installed || e.problem) ? "The Kanban pack is waiting for its Work plugins." : void 0 : "The Kanban pack is unavailable." : "Creating a board requires Work administration.";
    return this.readiness = { pack: t, enabled: s === void 0, message: s }, this.readiness;
  }
  async submit(n, t) {
    const { pack: s, enabled: e } = this.readiness, d = this.request ?? (e && s && n.trim() ? $(n, t, s.version, this.key()) : void 0);
    if (d) {
      this.request = d;
      try {
        const l = await this.create(d);
        return this.request = void 0, l;
      } catch (l) {
        throw l instanceof z && !l.retryable && (this.request = void 0), l;
      }
    }
  }
}
const J = { class: "kanban-modal-heading" }, L = { class: "kx-modal-head-icon" }, O = { class: "kx-modal-head-text" }, Q = ["id"], X = ["id"], Y = { class: "kanban-board-field" }, ee = ["for"], ae = { class: "kanban-board-field" }, te = ["for"], le = ["id"], ie = {
  key: 0,
  role: "status"
}, oe = { key: 1 }, se = {
  key: 2,
  role: "status"
}, re = {
  key: 3,
  role: "alert"
}, ne = {
  key: 4,
  role: "alert"
}, de = { key: 0 }, pe = /* @__PURE__ */ I({
  __name: "NewBoardDialog",
  props: {
    visible: { type: Boolean },
    work: {}
  },
  emits: ["update:visible", "created"],
  setup(x, { emit: n }) {
    const t = x, s = n, e = K(), d = _(""), l = _(""), C = _(!1), u = _(!1), m = _(!1), c = B(), w = B(), f = B(), U = H(), q = new j(t.work.createBoard, () => crypto.randomUUID()), y = T(() => !l.value.trim() || /^[A-Z][A-Z0-9]{1,9}$/.test(l.value.trim()));
    async function D() {
      const o = U();
      C.value = !0, c.value = void 0, w.value = void 0;
      try {
        const i = await t.work.packs();
        o() && (c.value = q.configure(i));
      } catch (i) {
        o() && (w.value = R(i));
      } finally {
        o() && (C.value = !1);
      }
    }
    E(() => t.visible, (o) => {
      o ? D() : U();
    }, { immediate: !0 });
    async function F() {
      if (!(u.value || !m.value && (!c.value?.enabled || !y.value))) {
        u.value = !0, f.value = void 0;
        try {
          const o = await q.submit(d.value, l.value);
          if (!o) return;
          d.value = "", l.value = "", s("update:visible", !1), s("created", o.board_id);
        } catch (o) {
          f.value = R(o);
        } finally {
          m.value = q.awaitingConfirmation, u.value = !1;
        }
      }
    }
    return (o, i) => (v(), A(a(M), {
      visible: x.visible,
      modal: "",
      "append-to": "self",
      draggable: !1,
      closable: !u.value,
      "close-on-escape": !u.value,
      "aria-labelledby": a(e) + "-heading",
      class: "kanban-new-board",
      "onUpdate:visible": i[3] || (i[3] = (p) => s("update:visible", p))
    }, {
      header: V(() => [
        r("div", J, [
          r("span", L, [
            h(a(S), {
              icon: "tabler:plus",
              "aria-hidden": "true"
            })
          ]),
          r("span", O, [
            r("span", {
              id: a(e) + "-heading",
              class: "kx-modal-head-title"
            }, "New board", 8, Q)
          ])
        ])
      ]),
      footer: V(() => [
        h(a(N), {
          label: "Cancel",
          severity: "secondary",
          outlined: "",
          disabled: u.value,
          onClick: i[2] || (i[2] = (p) => s("update:visible", !1))
        }, null, 8, ["disabled"]),
        h(a(N), {
          type: "submit",
          form: a(e) + "-form",
          label: m.value ? "Retry creation" : "Create board",
          loading: u.value,
          disabled: !m.value && (!d.value.trim() || !y.value || !c.value?.enabled)
        }, null, 8, ["form", "label", "loading", "disabled"])
      ]),
      default: V(() => [
        r("form", {
          id: a(e) + "-form",
          class: "kanban-board-form",
          onSubmit: G(F, ["prevent"])
        }, [
          r("div", Y, [
            r("label", {
              for: a(e) + "-name"
            }, "Board name", 8, ee),
            h(a(W), {
              id: a(e) + "-name",
              modelValue: d.value,
              "onUpdate:modelValue": i[0] || (i[0] = (p) => d.value = p),
              required: "",
              maxlength: "255",
              autofocus: "",
              disabled: u.value || m.value
            }, null, 8, ["id", "modelValue", "disabled"])
          ]),
          r("div", ae, [
            r("label", {
              for: a(e) + "-prefix"
            }, "Key prefix (optional)", 8, te),
            h(a(W), {
              id: a(e) + "-prefix",
              modelValue: l.value,
              "onUpdate:modelValue": i[1] || (i[1] = (p) => l.value = p),
              placeholder: "Generated by Work",
              maxlength: "10",
              invalid: !y.value,
              "aria-describedby": y.value ? void 0 : a(e) + "-prefix-error",
              disabled: u.value || m.value
            }, null, 8, ["id", "modelValue", "invalid", "aria-describedby", "disabled"]),
            y.value ? k("", !0) : (v(), b("small", {
              key: 0,
              id: a(e) + "-prefix-error"
            }, " Use 2–10 uppercase letters or digits, starting with a letter. ", 8, le))
          ]),
          C.value ? (v(), b("p", ie, "Checking the Kanban pack…")) : c.value?.pack ? (v(), b("p", oe, g(c.value.pack.title) + " · " + g(c.value.pack.version), 1)) : k("", !0),
          c.value?.message ? (v(), b("p", se, g(c.value.message), 1)) : k("", !0),
          w.value ? (v(), b("div", re, [
            P(g(w.value.message) + " ", 1),
            h(a(N), {
              type: "button",
              size: "small",
              text: "",
              label: "Retry",
              onClick: D
            })
          ])) : k("", !0),
          f.value ? (v(), b("div", ne, [
            r("p", null, g(f.value.message), 1),
            f.value.code ? (v(), b("small", de, g(f.value.code), 1)) : k("", !0)
          ])) : k("", !0)
        ], 40, X)
      ]),
      _: 1
    }, 8, ["visible", "closable", "close-on-escape", "aria-labelledby"]));
  }
});
export {
  pe as default
};
