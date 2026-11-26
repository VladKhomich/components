import { defineComponent as c, useModel as i, openBlock as d, createBlock as u, unref as e, withCtx as o, createVNode as t, createTextVNode as p, toDisplayString as m, renderSlot as f, mergeModels as x } from "vue";
import k from "primevue/accordion";
import v from "primevue/accordioncontent";
import _ from "primevue/accordionheader";
import g from "primevue/accordionpanel";
const y = /* @__PURE__ */ c({
  __name: "Disclosure",
  props: /* @__PURE__ */ x({
    label: {}
  }, {
    open: { type: Boolean, default: !1 },
    openModifiers: {}
  }),
  emits: ["update:open"],
  setup(n) {
    const l = i(n, "open");
    return (a, r) => (d(), u(e(k), {
      class: "kx-disclosure",
      value: l.value ? "content" : void 0,
      "onUpdate:value": r[0] || (r[0] = (s) => l.value = s === "content")
    }, {
      default: o(() => [
        t(e(g), {
          class: "kx-disclosure-panel",
          value: "content"
        }, {
          default: o(() => [
            t(e(_), { class: "kx-disclosure-toggle" }, {
              default: o(() => [
                p(m(n.label), 1)
              ]),
              _: 1
            }),
            t(e(v), { pt: {
              transition: { name: "kx-disclosure-motion" },
              contentWrapper: { class: "kx-disclosure-content" }
            } }, {
              default: o(() => [
                f(a.$slots, "default")
              ]),
              _: 3
            })
          ]),
          _: 3
        })
      ]),
      _: 3
    }, 8, ["value"]));
  }
});
export {
  y as _
};
