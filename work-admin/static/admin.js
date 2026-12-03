import { W as o, l as i } from "./wc-runtime-DvT3xAp0.js";
import { s as r } from "./styles-KZs8BiWT.js";
import { define as n } from "@wippy-fe/proxy";
const s = { type: "object", properties: { route: { type: "string", default: "" } } };
class e extends o {
  static get wippyConfig() {
    return { propsSchema: s, hostCssKeys: ["themeConfigUrl", "primeVueCssUrl", "iframeCssUrl"], inlineCss: r };
  }
  static get vueConfig() {
    return i(() => import("./admin-config-CXFGx5G3.js").then((t) => t.config), { surface: "page", loading: "Loading…", failed: "Could not load Work administration. Reload the page to try again.", timeout: 3e4 });
  }
}
async function f() {
  return e;
}
n(import.meta.url, e);
export {
  f as webComponent
};
