import "vue";
import "./wc-runtime-DRGsYlWr.js";
import "pinia";
import { e as i } from "./element-DN8RMT_f.js";
import { define as o } from "@wippy-fe/proxy";
const e = i(() => import("./settings-config-y5i-9NhL.js").then((t) => t.config), {
  type: "object",
  properties: {
    "board-id": { type: "string", default: "", description: "Board to administer." },
    "focus-back": { type: "boolean", default: !1, description: "Focus the first rail action when opening settings from the board picker." },
    route: { type: "string", description: "Section and selected row in System." },
    embedded: { type: "boolean", default: !1, description: "Fits in a System detail pane." }
  }
});
async function d() {
  return e;
}
o(import.meta.url, e);
export {
  d as webComponent
};
