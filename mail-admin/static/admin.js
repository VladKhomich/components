import { W as i, l as o } from "./wc-runtime-DvT3xAp0.js";
import { s as n } from "./styles-D06CzbHK.js";
import { define as r } from "@wippy-fe/proxy";
const s = { type: "object", properties: { route: { type: "string", default: "" } } };
class e extends i {
  static get wippyConfig() {
    return { propsSchema: s, hostCssKeys: ["themeConfigUrl", "primeVueCssUrl", "iframeCssUrl"], inlineCss: n };
  }
  static get vueConfig() {
    return o(() => import("./mount-BTZPgUYX.js").then((t) => t.config), { surface: "page", loading: "Loading…", failed: "Could not load Mail administration. Reload the page to try again.", timeout: 3e4 });
  }
}
async function f() {
  return e;
}
r(import.meta.url, e);
export {
  f as webComponent
};
