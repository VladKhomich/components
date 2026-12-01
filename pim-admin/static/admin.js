import "vue";
import "./wc-runtime-DRGsYlWr.js";
import "pinia";
import { e as o } from "./element-CpuCXiQr.js";
import { define as r } from "@wippy-fe/proxy";
const t = o(
  () => import("./admin-config-BxQV25_a.js").then((e) => e.config),
  { type: "object", properties: { route: { type: "string", default: "" } } }
);
async function f() {
  return t;
}
r(import.meta.url, t);
export {
  f as webComponent
};
