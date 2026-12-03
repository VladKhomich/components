import { W as i, l as o } from "./wc-runtime-DvT3xAp0.js";
import { s } from "./styles-D06CzbHK.js";
import { define as r } from "@wippy-fe/proxy";
const n = { type: "object", properties: { config: { type: "object" } } };
class e extends i {
  static get wippyConfig() {
    return { propsSchema: n, hostCssKeys: ["themeConfigUrl", "primeVueCssUrl", "iframeCssUrl"], inlineCss: s };
  }
  static get vueConfig() {
    return o(() => import("./mount-vX2W4sya.js").then((t) => t.config), { surface: "compact", loading: "Loading mail delivery settings…", failed: "Could not load the mail delivery settings. Reload the page to try again.", delay: 200, timeout: 3e4 });
  }
}
async function c() {
  return e;
}
r(import.meta.url, e);
export {
  c as webComponent
};
