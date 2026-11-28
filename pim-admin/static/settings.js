import "vue";
import "./wc-runtime-DRGsYlWr.js";
import "pinia";
import { e as o } from "./element-CpuCXiQr.js";
import { define as r } from "@wippy-fe/proxy";
const e = o(
  () => import("./settings-config-BQbksYBt.js").then((t) => t.config),
  { type: "object", properties: { "catalog-id": { type: "string", default: "" }, embedded: { type: "boolean", default: !1 }, route: { type: "string" }, "focus-back": { type: "boolean", default: !1 } } }
);
async function l() {
  return e;
}
r(import.meta.url, e);
export {
  l as webComponent
};
