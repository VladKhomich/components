import { W as i, l as o } from "./wc-runtime-BpDdIfjm.js";
import { s as n } from "./styles-r4t8FWRG.js";
import { define as s } from "@wippy-fe/proxy";
const r = { type: "object", properties: { route: { type: "string", default: "" } } };
class e extends i {
  static get wippyConfig() {
    return { propsSchema: r, hostCssKeys: ["themeConfigUrl", "primeVueCssUrl"], inlineCss: n };
  }
  static get vueConfig() {
    return o(() => import("./admin-config-DaEdQSeC.js").then((t) => t.config), { surface: "page", loading: "Loading…", failed: "Could not load Catalogs administration. Reload the page to try again.", timeout: 3e4 });
  }
}
async function g() {
  return e;
}
s(import.meta.url, e);
export {
  g as webComponent
};
