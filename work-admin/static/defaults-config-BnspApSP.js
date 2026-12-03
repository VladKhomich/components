import { u, P as k } from "./wc-runtime-DvT3xAp0.js";
import { defineComponent as f, ref as n, openBlock as o, createElementBlock as t, createElementVNode as l, createVNode as c, unref as s, createTextVNode as m } from "vue";
import { host as g } from "@wippy-fe/proxy";
import d from "primevue/button";
import { e as v } from "./mount-BIPmh404.js";
const y = {
  class: "work-stack work-pane",
  "aria-label": "Work application defaults"
}, w = { class: "work-row" }, _ = ["config"], b = {
  key: 1,
  class: "kx-loading",
  role: "status"
}, x = {
  key: 2,
  class: "kx-err",
  role: "alert"
}, V = /* @__PURE__ */ f({
  __name: "WorkDefaults",
  setup(h) {
    const a = n(!1), i = n(!0), p = JSON.stringify({ namespace: "kickside.work", title: "Work application defaults", icon: "tabler:settings", help: "Defaults apply to boards without a policy override. Use board settings for items, workflows, access and plugins." });
    async function r() {
      i.value = !0, a.value = await v("kickside-settings-provider"), i.value = !1;
    }
    return u(r), (B, e) => (o(), t("section", y, [
      l("div", w, [
        e[1] || (e[1] = l("p", { class: "work-muted work-small work-spacer" }, "Manage individual boards in Work Admin.", -1)),
        c(s(d), {
          label: "Board settings",
          severity: "secondary",
          outlined: "",
          onClick: e[0] || (e[0] = (C) => s(g).navigate("/system/work"))
        })
      ]),
      a.value ? (o(), t("kickside-settings-provider", {
        key: 0,
        config: s(p)
      }, null, 8, _)) : i.value ? (o(), t("p", b, "Loading application settings…")) : (o(), t("p", x, [
        e[2] || (e[2] = m("Application settings are unavailable.", -1)),
        c(s(d), {
          label: "Retry",
          severity: "secondary",
          outlined: "",
          onClick: r
        })
      ]))
    ]));
  }
}), E = { rootComponent: V, plugins: [k] };
export {
  E as config
};
