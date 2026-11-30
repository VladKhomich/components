import { P as u } from "./wc-runtime-DRGsYlWr.js";
import { defineComponent as k, ref as r, onMounted as f, openBlock as o, createElementBlock as t, createElementVNode as l, createVNode as c, unref as s, createTextVNode as m } from "vue";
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
}, B = /* @__PURE__ */ k({
  __name: "WorkDefaults",
  setup(C) {
    const n = r(!1), i = r(!0), p = JSON.stringify({ namespace: "kickside.work", title: "Work application defaults", icon: "tabler:settings", help: "Defaults apply to boards without a policy override. Use board settings for items, workflows, access and plugins." });
    async function a() {
      i.value = !0, n.value = await v("kickside-settings-provider"), i.value = !1;
    }
    return f(a), (N, e) => (o(), t("section", y, [
      l("div", w, [
        e[1] || (e[1] = l("p", { class: "work-muted work-small work-spacer" }, "Manage individual boards in Work Admin.", -1)),
        c(s(d), {
          label: "Board settings",
          severity: "secondary",
          outlined: "",
          onClick: e[0] || (e[0] = (V) => s(g).navigate("/system/work"))
        })
      ]),
      n.value ? (o(), t("kickside-settings-provider", {
        key: 0,
        config: s(p)
      }, null, 8, _)) : i.value ? (o(), t("p", b, "Loading application settings…")) : (o(), t("p", x, [
        e[2] || (e[2] = m("Application settings are unavailable.", -1)),
        c(s(d), {
          label: "Retry",
          severity: "secondary",
          outlined: "",
          onClick: a
        })
      ]))
    ]));
  }
}), E = { rootComponent: B, plugins: [u] };
export {
  E as config
};
