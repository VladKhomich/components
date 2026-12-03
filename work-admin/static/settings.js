import { W as i, l as o } from "./wc-runtime-DvT3xAp0.js";
import { s } from "./styles-KZs8BiWT.js";
import { define as n } from "@wippy-fe/proxy";
const r = {
  type: "object",
  properties: {
    "board-id": { type: "string", default: "", description: "Board to administer." },
    "focus-back": { type: "boolean", default: !1, description: "Focus the first rail action when opening settings from the board picker." },
    route: { type: "string", description: "Section and selected row in System." },
    embedded: { type: "boolean", default: !1, description: "Fits in a System detail pane." }
  }
};
class e extends i {
  static get wippyConfig() {
    return { propsSchema: r, hostCssKeys: ["themeConfigUrl", "primeVueCssUrl", "iframeCssUrl"], inlineCss: s };
  }
  static get vueConfig() {
    return o(() => import("./settings-config-BrVfoXxG.js").then((t) => t.config), { surface: "page", loading: "Loading board settings…", failed: "Could not load the board settings. Reload the page to try again.", timeout: 3e4 });
  }
}
async function c() {
  return e;
}
n(import.meta.url, e);
export {
  c as webComponent
};
