import "vue";
import "./wc-runtime-DRGsYlWr.js";
import "pinia";
import { e as o } from "./element-DN8RMT_f.js";
import { define as r } from "@wippy-fe/proxy";
const t = o(
  () => import("./defaults-config--vWOFamW.js").then((e) => e.config),
  { type: "object", properties: {} }
);
async function c() {
  return t;
}
r(import.meta.url, t);
export {
  c as webComponent
};
