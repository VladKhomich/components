import "vue";
import "./wc-runtime-DRGsYlWr.js";
import "pinia";
import { e as o } from "./element-DN8RMT_f.js";
import { define as r } from "@wippy-fe/proxy";
const t = o(
  () => import("./admin-config-wkasoEKB.js").then((e) => e.config),
  { type: "object", properties: { route: { type: "string", default: "" } } }
);
async function c() {
  return t;
}
r(import.meta.url, t);
export {
  c as webComponent
};
